extends SceneTree
## A robot that plays whole dungeons in the real game, the way somebody who's all right at it would. It
## only presses keys and looks around, it sees everything a quarter of a second late, and it gets
## things wrong as often as `skill` says. Afterwards it tells you how it went, room by room.
##
## godot --headless --path . --fixed-fps 30 --script tests/delver.gd -- seeds=1,2 gear=axe,pistol skill=0.7
##
## Other things you can add: least=-2 to start at the boss, delve=drowned_court for the one under the sea, omen=dark, sides=0 to skip the side rooms, least=5 for the first room it
## has to play (it's put down in front of it with nothing else done), minutes=30 to give up after.

const STEP := 1.0 / 30.0
const FLAT := Vector3(1.0, 0.0, 1.0)
const KEYS: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "run", "fire", "block", "use", "jump"]
const LATE := 8 # frames behind
const NOTICES := 0.35 # seconds before it sees a glowing circle

var main: Node
var dungeon: Dungeon
var player: Player
var fighter: Fighter

var skill := 0.7
var kit: Array[Gear] = []
var torch: Gear
var clock := 0.0
var give_up := 1800.0
var is_down := false
var is_out := false
var trouble: Array[String] = [] # things that shouldn't have happened

# What it's thinking.
var _seen: Array = []
var _decided: Dictionary[int, Dictionary] = {} # will it block this swing?
var _strafe := 1.0
var _strafe_left := 0.0
var _aim_off := Vector2.ZERO
var _aim_left := 0.0
var _swap_left := 0.0
var _jumped_at: Dictionary[int, bool] = {} # rings of fire it has made up its mind about

# How it's going.
var _health := 100.0
var _lost: Dictionary[String, float] = {} # health, by what took it
var _room_lost: Dictionary[String, float] = {}
var _room_low := 100.0
var _heard: Dictionary[String, float] = {} # when it last heard things close by
var _caught: Dictionary[int, bool] = {} # rings of fire that got it
var _story: Array[String] = []


func _initialize() -> void:
	var args := {"delve": "mount_cinder", "seeds": "1", "gear": "axe,pistol", "skill": "0.7", "sides": "1", "least": "0", "minutes": "30"}
	for each in OS.get_cmdline_user_args():
		var pair := each.split("=")
		args[pair[0]] = pair[1]
	skill = float(args.skill)
	give_up = float(args.minutes) * 60.0
	for number: String in args.seeds.split(","):
		await _play(int(number), args)
	quit()


func _play(number: int, args: Dictionary) -> void:
	seed(number)
	main = load("res://main.tscn").instantiate()
	main.save_file = "user://delver_%d_%s.tres" % [number, str(args.gear).validate_filename()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_file))
	root.add_child(main)
	await process_frame
	dungeon = main.dungeon
	player = main.player
	fighter = main.fighter
	main.spawn_menu.spawned.emit(main.villages()[0])
	for i in 5:
		await process_frame
	kit.clear()
	for title: String in args.gear.split(","):
		kit.append(load("res://combat/gear/%s.tres" % title))
	torch = load("res://combat/gear/torch.tres")
	for gear in kit:
		if gear not in main.captain.gear:
			main.captain.gear.append(gear)
	fighter.fell.connect(func() -> void: is_down = true)
	dungeon.leaving.connect(func() -> void: is_out = true)
	dungeon.made_noise.connect(func(title: String, where: Vector3, _pitch: float) -> void:
		if title == "pistol" or World.flat_distance(where, _you()) < 5.0:
			_heard[title] = clock)
	dungeon.prepare(number, load("res://dungeon/omens/%s.tres" % args.omen) if args.has("omen") else null, load("res://dungeon/delves/%s.tres" % args.delve))
	dungeon.finish()
	dungeon.enter()
	# Only what's inside the mountain has to run, which is much faster.
	main.set_process(false)
	main.world.process_mode = Node.PROCESS_MODE_DISABLED
	clock = 0.0
	is_down = false
	is_out = false
	trouble.clear()
	_story.clear()
	_lost.clear()
	_heard.clear()
	_caught.clear()
	_health = fighter.health
	hold(kit[0])
	var started := Time.get_ticks_msec()
	await _explore(args.sides == "1", int(args.least))
	var haul := dungeon.haul
	var worth := haul.gold
	for good in haul.goods:
		worth += good.value
	for burden in main.porter.burdens:
		worth += burden.prize.worth
	var where: String = dungeon.here.plan.title if dungeon.here is Room else "a tunnel"
	var ending := "got out" if is_out else "FELL in %s" % where if is_down else "GAVE UP in %s" % where
	print("seed %d, %s, %s, skill %.1f: %s after %d:%02d with %d gold (%d and %d things), %d broken | brands: %s | lost %s | %d s to run" % [number, dungeon.omen.title, args.gear, skill, ending, int(clock) / 60, int(clock) % 60, worth, haul.gold, haul.goods.size() + haul.gear.size(), haul.broken, ", ".join(dungeon.brands.map(func(brand: Brand) -> String: return brand.title)), _describe(_lost), (Time.get_ticks_msec() - started) / 1000])
	for line in _story:
		print("    ", line)
	for line in trouble:
		print("    TROUBLE: ", line)
	_let_go()
	_seen.clear()
	_decided.clear()
	_jumped_at.clear()
	main.free()
	for i in 3:
		await process_frame


func _describe(list: Dictionary[String, float]) -> String:
	var parts: Array[String] = []
	var order := list.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return list[a] > list[b])
	for each: String in order:
		parts.append("%d to %s" % [roundi(list[each]), each])
	return ", ".join(parts) if parts else "nothing"


# --- The way through ------------------------------------------------------------------

func _explore(with_sides: bool, least: int) -> void:
	var way: Array[Room] = dungeon.rooms.filter(func(room: Room) -> bool: return not room.plan.is_side)
	if least < 0: # counted from the end: -2 starts at the boss
		least += way.size()
	for i in way.size():
		var room := way[i]
		if i < least:
			continue
		if i > 0 and i == least:
			_put_in(room)
		await _do_room(room)
		if with_sides and room is not HoardRoom:
			for tunnel in dungeon.plan.tunnels:
				if tunnel.from == room.plan and tunnel.to.is_side and _is_up():
					await _do_side(room, tunnel)
		if not _is_up():
			return
		if i + 1 < way.size():
			await _rest_up()
			await _travel(_tunnel_between(room, way[i + 1]), room, way[i + 1])


## In front of a room's first door, as if it had walked there.
func _put_in(room: Room) -> void:
	var door := room.plan.doors[0]
	player.go_ashore(dungeon.to_global(door.spot - door.out * 1.0 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))
	dungeon.go_to(room)


func _tunnel_between(room: Room, other: Room) -> TunnelPlan:
	for tunnel in dungeon.plan.tunnels:
		if tunnel.from == room.plan and tunnel.to == other.plan:
			return tunnel
	return null


func _is_up() -> bool:
	return not is_down and not is_out and clock < give_up


## Plays one room to the end, and writes down how it went.
func _do_room(room: Room) -> void:
	var began := clock
	_room_lost.clear()
	_room_low = fighter.health
	var gold := dungeon.haul.gold
	await _wait(1.5) # has a look round
	if room is ShrineRoom:
		await _choose_a_brand(room)
	elif room is GauntletRoom:
		await _run_the_gauntlet(room)
	elif room is DriftRoom:
		await _drift_across(room)
	elif room is MirrorRoom:
		await _turn_the_mirrors(room)
	elif room is LanternRoom:
		await _follow_the_fish(room)
	elif room is CrossingRoom:
		await _cross(room)
	elif room is BrazierRoom:
		await _light_the_fires(room)
	elif room is BellRoom:
		await _ring_the_bells(room)
	elif room is CannonRoom:
		await _fire_the_cannon(room)
	elif room is FightRoom:
		await _win(room)
	elif room is HoardRoom:
		await _take_everything(room)
	if room is not HoardRoom:
		await _loot(room)
	var kind: String = RoomPlan.Kind.keys()[room.plan.kind]
	if room is HallRoom:
		kind += " " + HallRoom.Goal.keys()[room.goal]
	elif room.plan.kind in [RoomPlan.Kind.RIDDLE, RoomPlan.Kind.ARENA, RoomPlan.Kind.CROSSING]:
		kind += " " + str(room.get_script().get_global_name() if room is not CrossingRoom or room is DriftRoom else RoomShapes.Crossing.keys()[room.plan.variant])
	_story.append("%-26s %3d s, lowest %3d, +%d gold, lost %s" % [kind, roundi(clock - began), roundi(_room_low), dungeon.haul.gold - gold, _describe(_room_lost)])


## Down a side tunnel and back again.
func _do_side(room: Room, tunnel: TunnelPlan) -> void:
	var side := dungeon.rooms[tunnel.to.index]
	if side is VaultRoom and not dungeon.has_key:
		return
	await _rest_up()
	if tunnel.is_secret and randf() < 0.35:
		return # it didn't spot the crack
	if tunnel.is_secret and not await _break_through(room, tunnel):
		return
	if side is VaultRoom:
		await _walk_to(room, tunnel.start.at, 1.0)
		await _along(tunnel, true, side)
		await _use(side, "Unlock the vault")
		await _wait(2.0)
	await _travel(tunnel, room, side)
	await _do_room(side)
	if _is_up():
		await _travel(tunnel, room, side, false)


func _break_through(room: Room, tunnel: TunnelPlan) -> bool:
	var wall: Breakable = room._weak_walls[room.plan.doors.find(tunnel.start)]
	var door := tunnel.start
	await _walk_to(room, door.at - door.way * 1.9, 0.5)
	hold(kit[0])
	var left := 14.0
	while _is_up() and not wall.is_broken and left > 0.0:
		_look_at(wall.heart(), 400.0)
		await _frame(Vector3.ZERO, false, ["fire"])
		left -= STEP
	if not wall.is_broken and _is_up():
		trouble.append("couldn't break the wall in %s" % room.plan.title)
	return wall.is_broken


## Waits until it feels better.
func _rest_up() -> void:
	var left := 14.0
	while _is_up() and fighter.health < 90.0 and left > 0.0:
		await _frame()
		left -= STEP


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and _is_up():
		if _is_fighting():
			await _fight()
		if _ghost_is_close() and dungeon.here is Room:
			await _frame(_steer(dungeon.here, ((_you() - dungeon._oddities._ghost.global_position) * FLAT).normalized()))
			continue
		await _frame()
		left -= STEP


## It walks round it, most of the time.
func _ghost_is_close() -> bool:
	if not dungeon.omen.is_haunted or not dungeon._oddities._ghost or dungeon._oddities._ghost._away > 0.0:
		return false
	return World.flat_distance(dungeon._oddities._ghost.global_position, _you()) < lerpf(1.6, 3.0, skill)


# --- Walking --------------------------------------------------------------------------

func _you() -> Vector3:
	return player.global_position


func _let_go() -> void:
	for key in KEYS:
		Input.action_release(key)


## One frame of the game with these keys down. `way` is where to walk, in the world.
func _frame(way := Vector3.ZERO, is_running := false, keys: Array[String] = []) -> void:
	_let_go()
	var to := Basis(Vector3.UP, deg_to_rad(player.yaw)).inverse() * way
	if to.z < -0.38:
		Input.action_press("move_forward")
	if to.z > 0.38:
		Input.action_press("move_back")
	if to.x < -0.38:
		Input.action_press("move_left")
	if to.x > 0.38:
		Input.action_press("move_right")
	if is_running:
		Input.action_press("run")
	for key in keys:
		Input.action_press(key)
	main._explore(STEP)
	await process_frame
	clock += STEP
	_keep_count()


## Works out what hurt.
func _keep_count() -> void:
	var lost := _health - fighter.health
	_health = fighter.health
	_room_low = minf(_room_low, _health)
	if lost < 0.4:
		return
	var what := _what_hit_it()
	_lost[what] = _lost.get(what, 0.0) + lost
	_room_lost[what] = _room_lost.get(what, 0.0) + lost


func _what_hit_it() -> String:
	if dungeon.here is GauntletRoom:
		return "traps"
	for each in dungeon.fight.get_children():
		if each is Shockwave and each._has_hit and not _caught.has(each.get_instance_id()):
			_caught[each.get_instance_id()] = true
			return "rings of fire"
	var latest := clock - 0.1
	var what := ""
	var sounds := {"sizzle": "lava", "zap": "stings", "flames": "vents", "boom": "explosions", "pistol": "shots", "ghost": "the ghost"}
	for title: String in sounds:
		if _heard.get(title, -9.0) > latest:
			latest = _heard[title]
			what = sounds[title]
	var closest := 6.0
	for guardian in dungeon.fight.standing():
		var away := World.flat_distance(guardian.position, _you())
		if guardian.mood in [Guardian.Mood.STRIKE, Guardian.Mood.RECOVER] and guardian._time < 0.3 and away < closest and what != "lava":
			closest = away
			what = guardian.foe.title
	if what == "" and dungeon.omen.is_haunted:
		return "the ghost"
	return what if what != "" else "something"


func _turn_to(yaw: float, pitch: float, speed: float) -> void:
	player.yaw += clampf(rad_to_deg(angle_difference(deg_to_rad(player.yaw), deg_to_rad(yaw))), -speed * STEP, speed * STEP)
	player.pitch = move_toward(player.pitch, pitch, speed * 0.7 * STEP)


func _look_at(point: Vector3, speed := 330.0, off := Vector2.ZERO) -> void:
	var to := point - player.camera.global_position
	_turn_to(rad_to_deg(atan2(-to.x, -to.z)) + off.x, rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())) + off.y, speed)


## Walks to a spot in a room, and fights whatever turns up on the way.
func _walk_to(room: Room, spot: Vector2, close := 0.6, limit := 30.0) -> bool:
	return await _go_to(room, room.to_global(room.on_floor(spot)), close, limit)


func _go_to(room: Room, where: Vector3, close := 0.6, limit := 30.0) -> bool:
	var left := limit
	var was := _you()
	var stuck := 0.0
	while _is_up() and left > 0.0:
		if _is_fighting():
			await _fight()
			continue
		var to := (where - _you()) * FLAT
		if to.length() < close:
			return true
		if not room.holds(_you(), -0.6):
			var before := clock
			await _come_back(room)
			left -= clock - before + STEP
			continue
		var next := room.next_step(_you(), where)
		var way := ((next - _you()) * FLAT).normalized()
		if way == Vector3.ZERO:
			way = to.normalized()
		if _ghost_is_close():
			await _frame(_steer(room, (_you() - dungeon._oddities._ghost.global_position) * FLAT), true)
			continue
		_turn_to(rad_to_deg(atan2(-way.x, -way.z)), 0.0, 420.0)
		var keys: Array[String] = []
		if stuck > 0.8:
			keys.append("jump")
			way = way.rotated(Vector3.UP, _strafe * 0.9)
		if stuck > 1.6:
			stuck = 0.0
			_strafe = -_strafe
		await _frame(way, to.length() > 3.0, keys)
		stuck = stuck + STEP if was.distance_to(_you()) < 1.0 * STEP else maxf(stuck - STEP * 2.0, 0.0)
		was = _you()
		left -= STEP
	return false


## It ran off down a tunnel, away from the ghost.
func _come_back(room: Room) -> void:
	var best: TunnelPlan = null
	var closest := INF
	for door in room.plan.doors:
		if not door.tunnel:
			continue
		for point in door.tunnel.line:
			var away := dungeon.to_global(point).distance_to(_you())
			if away < closest:
				closest = away
				best = door.tunnel
	if not best:
		return
	var is_forwards := room.plan.doors.has(best.end)
	await _along(best, is_forwards, room)
	var door := best.end if is_forwards else best.start
	var inside := dungeon.to_global(door.spot - door.out * 1.6)
	var left := 4.0
	while _is_up() and left > 0.0 and World.flat_distance(_you(), inside) > 0.6:
		var way := ((inside - _you()) * FLAT).normalized()
		_turn_to(rad_to_deg(atan2(-way.x, -way.z)), 0.0, 420.0)
		await _frame(way, true)
		left -= STEP


## Out of one room, down a tunnel and into the next.
func _travel(tunnel: TunnelPlan, from: Room, to: Room, forwards := true) -> void:
	var out := tunnel.start if forwards else tunnel.end
	var into := tunnel.end if forwards else tunnel.start
	var first := from if forwards else to
	var second := to if forwards else from
	await _walk_to(first, out.at - out.way * 1.6, 1.0)
	await _along(tunnel, forwards, second)
	var left := 12.0
	var inside := dungeon.to_global(into.spot - into.out * (2.6 if second is not FightRoom else 1.2))
	while _is_up() and left > 0.0 and World.flat_distance(_you(), inside) > 0.7:
		var way := ((inside - _you()) * FLAT).normalized()
		_turn_to(rad_to_deg(atan2(-way.x, -way.z)), 0.0, 420.0)
		await _frame(way)
		left -= STEP
	if left <= 0.0 and _is_up():
		trouble.append("couldn't get from %s to %s: %.1f m away" % [first.plan.title, second.plan.title, World.flat_distance(_you(), inside)])
		player.go_ashore(inside + Vector3.UP * 0.2, player.yaw)


## Down the middle of a tunnel, as far as the door at the other end (or the gate, if it's shut).
func _along(tunnel: TunnelPlan, forwards: bool, _into: Room) -> void:
	var line := Array(tunnel.line)
	if not forwards:
		line.reverse()
	var closest := 0
	for i in line.size():
		if World.flat_distance(dungeon.to_global(line[i]), _you()) < World.flat_distance(dungeon.to_global(line[closest]), _you()):
			closest = i
	for i in range(closest + 1, line.size() - 1):
		var point: Vector3 = dungeon.to_global(line[i])
		var left := 5.0
		while _is_up() and left > 0.0 and World.flat_distance(_you(), point) > 0.7:
			var way := ((point - _you()) * FLAT).normalized()
			_turn_to(rad_to_deg(atan2(-way.x, -way.z)), 0.0, 420.0)
			await _frame(way, true)
			left -= STEP
			if i >= line.size() - 3 and left < 3.0:
				break # there's a gate in the way


# --- Using things ---------------------------------------------------------------------

## Walks up to something and presses E. `words` is how its prompt starts.
func _use(room: Room, words: String, limit := 30.0) -> bool:
	var spot := _find_spot(room, words)
	if not spot:
		trouble.append("nothing called '%s' in %s" % [words, room.plan.title])
		return false
	var left := limit
	var near := 1.5
	while _is_up() and left > 0.0 and is_instance_valid(spot) and spot.enabled and spot.is_visible_in_tree():
		if _is_fighting():
			await _fight()
			continue
		if main._spot != spot:
			var before := clock
			if World.flat_distance(_you(), spot.global_position) > near:
				await _go_to(room, spot.global_position, near, 10.0)
			for i in 8:
				_look_at(spot.global_position, 500.0)
				await _frame()
			near = maxf(near - 0.3, 0.6)
			left -= clock - before
			continue
		if spot.hold > 0.0:
			await _frame(Vector3.ZERO, false, ["use"])
			if not is_instance_valid(spot) or main._held == 0.0 and left < limit - 0.2:
				return true
		else:
			await _frame(Vector3.ZERO, false, ["use"])
			await _frame()
			return true
		left -= STEP
	if left <= 0.0:
		trouble.append("couldn't use '%s' in %s (%.1f m away, height %.1f)" % [words, room.plan.title, World.flat_distance(_you(), spot.global_position), spot.global_position.y - _you().y])
		return false
	return true


func _find_spot(room: Room, words: String) -> Spot:
	var best: Spot = null
	for spot: Spot in get_nodes_in_group("spots"):
		var is_in_here := room.is_ancestor_of(spot) or spot.get_parent() is Burden and room.holds(spot.global_position)
		if spot.enabled and is_in_here and spot.is_visible_in_tree() and spot.prompt.begins_with(words):
			if not best or World.flat_distance(spot.global_position, _you()) < World.flat_distance(best.global_position, _you()):
				best = spot
	return best


## Opens every chest, scoops up the gold and smashes most of the urns.
func _loot(room: Room) -> void:
	await _wait(0.3)
	for chest in room.chests:
		if room is CrossingRoom:
			break # it had its chance on the way over
		var left := 3.0
		while _is_up() and not chest.is_open and not chest.spot.enabled and left > 0.0: # it's still coming up
			await _frame()
			left -= STEP
		if _is_up() and not chest.is_open:
			if not await _use(room, "Open the strongbox"):
				return
			await _wait(0.8)
	while _is_up() and _find_spot(room, "Scoop up"):
		if not await _use(room, "Scoop up"):
			return
	hold(kit[0])
	for urn in room._urns:
		if _is_up() and not urn.is_broken and randf() < 0.6 and room.can_stand(urn.global_position):
			pass
		if _is_up() and not urn.is_broken and randf() < 0.6:
			if room is CrossingRoom and signf(room.to_local(urn.global_position).z) != signf(room.to_local(_you()).z):
				continue
			if not await _go_to(room, urn.global_position, 1.7, 9.0):
				continue
			var left := 2.5
			while _is_up() and not urn.is_broken and left > 0.0:
				if _is_fighting():
					await _fight()
				_look_at(urn.heart(), 500.0)
				await _frame(((urn.global_position - _you()) * FLAT).normalized() if World.flat_distance(_you(), urn.global_position) > 1.6 else Vector3.ZERO, false, ["fire"])
				left -= STEP


func _choose_a_brand(room: ShrineRoom) -> void:
	await _walk_to(room, room.plan.outline[1].at, 1.0)
	await _wait(9.0) # reads all three
	var brand: Brand = room.offers.pick_random()
	await _use(room, brand.title)
	if not room.has_chosen and _is_up():
		trouble.append("couldn't take %s" % brand.title)


func _take_everything(room: HoardRoom) -> void:
	await _loot(room)
	await _use(room, "Take ")
	await _wait(1.0)
	for i in 3: # two chests and an idol
		if await _use(room, "Pick up the"):
			await _wait(0.5)
			if i < 2:
				await _use(room, "Send the")
				await _wait(6.2)
	if dungeon.haul.sent.size() != 2 or not main.porter.yours:
		trouble.append("only sent up %d things" % dungeon.haul.sent.size())
	await _use(room, "Ride the")
	if not is_out and _is_up():
		trouble.append("the lift didn't work")


# --- Puzzles --------------------------------------------------------------------------

func _light_the_fires(room: BrazierRoom) -> void:
	hold(torch)
	await _walk_to(room, room.plan.doors[0].at.normalized() * 1.7, 0.5)
	await _wait(18.0) # turns the map round in its head
	var tries := 0
	while _is_up() and not room.is_solved and tries < 8:
		tries += 1
		var order: Array = room.wanted.duplicate()
		if tries == 1 and randf() > skill:
			order.push_front([0, 1, 2, 3, 4, 5].filter(func(i: int) -> bool: return i not in room.wanted).pick_random())
		for which: int in order:
			if room._is_lit[which] or room.is_solved:
				continue
			hold(torch)
			var spot := room._spots[which]
			await _walk_to(room, spot - spot.normalized() * 1.5, 0.5)
			var left := 3.0
			while _is_up() and not room._is_lit[which] and not room.is_solved and left > 0.0:
				if _is_fighting():
					await _fight()
				hold(torch)
				_look_at(room.to_global(room.on_floor(spot, 1.1)), 500.0)
				await _frame(Vector3.ZERO, false, ["use"])
				await _frame()
				left -= STEP * 2.0
			if which not in room.wanted:
				await _wait(1.5)
				break
	if not room.is_solved and _is_up():
		trouble.append("couldn't light the fires")
	hold(kit[0])


func _turn_the_mirrors(room: MirrorRoom) -> void:
	await _walk_to(room, Vector2.ZERO, 1.0)
	await _wait(20.0) # follows the light round with its finger
	var tries := 0
	while _is_up() and not room.is_solved and tries < 40:
		tries += 1
		var wrong: Array = range(MirrorRoom.MIRRORS).filter(func(i: int) -> bool: return room.ways[i][room.turned[i]] != room.order[room.order.find(i) + 1] if room.order.find(i) < 3 else room.ways[i][room.turned[i]] != MirrorRoom.AT_SHELL)
		if wrong.is_empty():
			break
		var which: int = wrong.pick_random() if randf() < lerpf(0.7, 0.95, skill) else randi() % 4
		var spot := room._spots[which]
		await _walk_to(room, spot - spot.normalized() * 1.4, 0.4)
		var was := room.turned[which]
		var left := 2.0
		while _is_up() and room.turned[which] == was and not room.is_solved and left > 0.0:
			if _is_fighting():
				await _fight()
			_look_at(room.to_global(room.on_floor(spot, 1.2)), 500.0)
			await _frame()
			await _frame(Vector3.ZERO, false, ["use"])
			left -= STEP * 2.0
		await _wait(0.8)
	if not room.is_solved and _is_up():
		trouble.append("couldn't turn the mirrors")


func _follow_the_fish(room: LanternRoom) -> void:
	var tries := 0
	while _is_up() and not room.is_solved and tries < 6:
		tries += 1
		var start := room.middle_of(room.path[0]) + Vector2(0.0, 2.2)
		await _walk_to(room, start, 0.4)
		await _wait(16.0) # watches it go round
		var was := room.done
		for i in room.done: # back along the ones that are lit
			if not _is_fighting() and i < room.done:
				await _stroll(room, room.on_floor(room.middle_of(room.path[i])), 2.5)
		while _is_up() and not room.is_solved:
			if _is_fighting():
				break
			var plate := room.path[room.done]
			if randf() > lerpf(0.94, 0.995, skill):
				plate.x += 1 if plate.x < LanternRoom.ACROSS - 1 else -1
			var spot := room.middle_of(plate)
			await _stroll(room, room.on_floor(spot), 2.5)
			await _frame()
			if room.done <= was and _is_up():
				break
			was = room.done
		if _is_fighting():
			await _fight()
	if not room.is_solved and _is_up():
		trouble.append("couldn't follow the fish")


func _ring_the_bells(room: BellRoom) -> void:
	await _walk_to(room, room.plan.doors[0].at.normalized() * 2.0, 0.6)
	var tries := 0
	while _is_up() and not room.is_solved and tries < 60:
		tries += 1
		while _is_up() and room._playing >= 0:
			if _is_fighting():
				await _fight()
			await _frame()
		var note: int = room.tunes[room.round_now][room.heard]
		if randf() > lerpf(0.93, 1.0, skill):
			note = (note + 1 + randi() % 3) % 4
		var spot := room._spots[note]
		await _walk_to(room, spot - spot.normalized() * 1.1, 0.4)
		var left := 2.0
		while _is_up() and room._rung[note] > 0.5 and not room.is_solved and room._playing < 0 and left > 0.0:
			if _is_fighting():
				await _fight()
			_look_at(room.to_global(room.on_floor(spot, 1.3)), 500.0)
			await _frame()
			await _frame(Vector3.ZERO, false, ["use"])
			left -= STEP * 2.0
	if not room.is_solved and _is_up():
		trouble.append("couldn't ring the bells")


func _fire_the_cannon(room: CannonRoom) -> void:
	await _wait(4.0)
	var tries := 0
	while _is_up() and room.step < CannonRoom.Step.FIRE and tries < 12:
		tries += 1
		if not room._carried:
			await _use(room, "Pick up a keg" if room.step == CannonRoom.Step.POWDER else "Pick up a cannonball")
		if room._carried:
			await _use(room, "Load the")
	if room.step == CannonRoom.Step.FIRE:
		await _use(room, "Light the fuse")
	var way := room._gun_at().basis.z
	await _walk_to(room, room._gun - Vector2(way.x, way.z) * 3.5, 0.8, 1.5)
	await _wait(1.6)
	if not room.is_solved and _is_up():
		trouble.append("couldn't fire the cannon (step %d)" % room.step)


# --- Traps ----------------------------------------------------------------------------

## Stops in front of every trap and goes when it looks right.
func _run_the_gauntlet(room: GauntletRoom) -> void:
	var traps := room.traps.duplicate()
	traps.sort_custom(func(a: Trap, b: Trap) -> bool: return a.position.z > b.position.z)
	var stops: Array[float] = [traps[0].position.z + 1.9]
	for i in traps.size():
		var gap: float = traps[i].position.z - traps[i + 1].position.z if i + 1 < traps.size() else 4.0
		stops.append(traps[i].position.z - minf(gap * 0.5, 1.9))
	await _wait(3.0)
	var i := 0
	var tries := 0
	while _is_up() and i < traps.size() and tries < 90:
		tries += 1
		var here := room.to_local(_you())
		# It might have been knocked back, or a long way on.
		i = 0
		while i < traps.size() and here.z < traps[i].position.z - 0.75:
			i += 1
		if i == traps.size():
			break
		if absf(here.z - stops[i]) > 0.45:
			await _stroll(room, Vector3(here.x, 0.0, stops[i]), 2.0)
			here = room.to_local(_you())
		var plan := _plan_a_dash(room, traps, i, here, stops[i + 1])
		if plan.is_empty():
			await _frame()
			continue
		await _wait(maxf(plan.wait + randfn(0.0, 0.16 * (1.35 - skill)), 0.0))
		await _stroll(room, plan.to, 2.2, true)
	if tries >= 90 and _is_up():
		trouble.append("couldn't get past the traps")
	await _walk_to(room, _door_on(room).at - _door_on(room).way * 3.0, 1.0)


## When to go, and where to, so that nothing hits it on the way. It thinks it can judge that to
## a tenth of a second.
func _plan_a_dash(room: GauntletRoom, traps: Array, which: int, from: Vector3, stop: float) -> Dictionary:
	var speed := (Player.SEA_RUN if player.is_sunk else Player.RUN) * dungeon.powers.speed
	for wait in range(0, 50):
		for lane: float in [from.x, 0.0, -1.75, 1.75, -2.4, 2.4]:
			var to := Vector3(lane, 0.0, stop)
			var seconds := from.distance_to(to) / speed + 0.12
			var is_fine := true
			for k in range(-1, ceili(seconds / 0.05) + 2):
				var share := clampf((k * 0.05 - 0.1) / (seconds - 0.12), 0.0, 1.0)
				var spot := from.lerp(to, share)
				for trap: Trap in traps.slice(maxi(which - 1, 0), which + 2):
					if trap.is_risky(spot - trap.position, dungeon.clock + wait * 0.1 + k * 0.05):
						is_fine = false
						break
				if not is_fine:
					break
			if is_fine:
				return {"wait": wait * 0.1, "to": to}
	return {}


## Straight to a spot in this room.
func _stroll(room: Room, to: Vector3, limit: float, is_running := false) -> void:
	var left := limit
	while _is_up() and left > 0.0:
		var away := (room.to_global(to) - _you()) * FLAT
		if away.length() < (0.35 if is_running else 0.2):
			return
		_turn_to(rad_to_deg(atan2(room.global_basis.z.x, room.global_basis.z.z)), 0.0, 500.0)
		await _frame(away.normalized(), is_running)
		left -= STEP


func _door_on(room: Room) -> RoomPlan.Door:
	for door in room.plan.doors:
		if room.is_way_on(door):
			return door
	return room.plan.doors[0]


# --- Jumping across lava --------------------------------------------------------------

func _cross(room: CrossingRoom) -> void:
	await _wait(2.0)
	var tries := 0
	var has_prize := room.chests.is_empty()
	var falls := 0
	while _is_up() and tries < 120:
		tries += 1
		var here := room.to_local(_you())
		if here.z < -room.edge - 0.3 and player.is_on_floor():
			break
		var on := _step_under(room)
		if on < 0 and here.z < room.edge - 1.0 and player.is_on_floor():
			var chest := room.chests[0] if room.chests else null
			if chest and not chest.is_open:
				await _use(room, "Open the strongbox")
				has_prize = true
			await _hop(room, null, _closest_step(room)) # back from the chest
			continue
		if on >= 0 and not has_prize and absf(room._prize_stone.y - room.steps[on].position.z) < 0.5:
			has_prize = randf() > 0.7 # it isn't worth it for everybody
			if not has_prize:
				has_prize = true
				await _hop_to(room, func(_when: float) -> Vector3: return Vector3(room._prize_stone.x, 0.0, room._prize_stone.y), 1.35, 1.0)
				continue
		var fell := dungeon.haul.rooms # nothing changes this in here
		var before := _lost.get("lava", 0.0) as float
		await _hop(room, room.steps[on] if on >= 0 else null, on + 1)
		if (_lost.get("lava", 0.0) as float) > before or fell != dungeon.haul.rooms:
			falls += 1
			await _rest_up()
	if tries >= 120 and _is_up():
		trouble.append("couldn't get across %s" % room.plan.title)
	if _is_up():
		_story.append("    %d falls" % falls)
	await _wait(0.3)
	while _is_up() and _is_fighting():
		await _fight()


## Which step it's standing on, or -1.
func _step_under(room: CrossingRoom) -> int:
	for i in room.steps.size():
		var to := _you() - room.steps[i].global_position
		if Vector2(to.x, to.z).length() < 1.7 and absf(to.y) < 0.6:
			return i
	return -1


func _closest_step(room: CrossingRoom) -> int:
	var best := 0
	for i in room.steps.size():
		if World.flat_distance(room.steps[i].global_position, _you()) < World.flat_distance(room.steps[best].global_position, _you()):
			best = i
	return best


func _hop(room: CrossingRoom, _from: Node3D, to: int) -> void:
	if to >= room.steps.size(): # dry land
		await _hop_to(room, func(_when: float) -> Vector3:
			var here := room.to_local(_you())
			return Vector3(clampf(here.x, -5.0, 5.0), 0.0, -room.edge - 1.2), 1.4, 1.3)
		return
	var step := room.steps[to]
	if step is FloatStone:
		var stone: FloatStone = step
		var left := 8.0
		while _is_up() and (stone._is_sinking or stone.position.y < stone._top - 0.15) and left > 0.0 and _step_under(room) < 0:
			await _frame()
			left -= STEP
		await _hop_to(room, func(_when: float) -> Vector3: return stone.position, stone.radius, 0.9)
	else:
		var slab: HangingSlab = step
		await _hop_to(room, slab.place_at, HangingSlab.HALF, 0.75)


## Runs up, jumps at the edge, and steers in the air. `place` says where it'll be at some moment.
func _hop_to(room: CrossingRoom, place: Callable, wide: float, need: float) -> void:
	var flight := 2.0 * Player.JUMP * dungeon.powers.spring / Player.GRAVITY
	var late := absf(randfn(0.0, 0.09 * (1.4 - skill)))
	var left := 9.0
	var is_in_air := false
	var off := Vector3(randfn(0.0, 0.16), 0.0, randfn(0.0, 0.16)) * (1.5 - skill)
	if randf() < (1.0 - skill) * 0.25: # everybody gets one wrong now and then
		off += Vector3.BACK.rotated(Vector3.UP, randf() * TAU) * randf_range(0.9, 1.7)
	while _is_up() and left > 0.0:
		left -= STEP
		var here := room.to_local(_you())
		if not is_in_air:
			var target: Vector3 = place.call(dungeon.clock + flight + 0.06) + off
			var to := (target - here) * FLAT
			var on := _step_under(room)
			var edge := 0.0 # how far it is to the edge of what it's on, that way
			var way := to.normalized()
			if on >= 0:
				var step := room.steps[on]
				var middle := (here - step.position) * FLAT
				var reach: float = step.radius if step is FloatStone else HangingSlab.HALF / maxf(absf(way.x), absf(way.z))
				edge = reach - middle.dot(way)
			elif absf(here.z) > room.edge - 0.4:
				edge = absf(here.z) - room.edge - 0.12 if absf(target.z) < room.edge else 0.0 # it's round, so it's steep before you get there
			else: # on the stone with the chest
				edge = 1.35 - ((here - Vector3(room._prize_stone.x, 0.0, room._prize_stone.y)) * FLAT).dot(way)
			var far := to.length() - wide
			var line_up := absf(target.x - here.x) if on >= 0 or absf(here.z) > room.edge - 0.4 else 0.0
			if absf(here.z) > room.edge + 0.65 and on < 0: # up to the edge first, straight in front of it
				var stand := Vector3(clampf(target.x if wide > 1.1 else step_middle(room, target), -6.0, 6.0), 0.0, signf(here.z) * (room.edge + 0.45))
				_face(room, to)
				await _frame(room.global_basis * ((stand - here) * FLAT).normalized())
				continue
			var is_reachable := to.length() < flight * Player.RUN * dungeon.powers.speed * 0.8 + maxf(edge, 0.0)
			var is_time := is_reachable and (line_up < need or wide > 1.1 and wide < 1.3)
			_face(room, to)
			if not is_time:
				# Waits near the middle of where it is.
				var home := room.steps[on].position if on >= 0 else here
				var back := (home - here) * FLAT
				await _frame(room.global_basis * back.normalized() if back.length() > 0.4 else Vector3.ZERO)
				continue
			if edge > 0.28:
				await _frame(room.global_basis * way, far > 2.6)
				continue
			if late > 0.0 and edge > 0.02:
				late -= STEP
				await _frame(room.global_basis * way * 0.0)
				continue
			await _frame(room.global_basis * way, far > 2.6, ["jump"])
			is_in_air = true
			left = 2.0
			continue
		if player.is_on_floor():
			return
		if dungeon.here != room:
			return
		var seconds := maxf((player.velocity.y + sqrt(maxf(player.velocity.y * player.velocity.y + 2.0 * Player.GRAVITY * maxf(here.y, 0.0), 0.0))) / Player.GRAVITY, 0.05)
		var goal: Vector3 = place.call(dungeon.clock + seconds) + off
		var velocity := room.global_basis.inverse() * player.velocity
		var glide := (1.0 - exp(-1.5 * seconds)) / 1.5
		var miss := (goal - here) * FLAT - velocity * FLAT * glide
		_face(room, goal - here)
		await _frame(room.global_basis * miss.normalized() if miss.length() > 0.15 else Vector3.ZERO, (goal - here).length() > 2.0)


## Somewhere in the middle of the way a slab swings.
func step_middle(room: CrossingRoom, target: Vector3) -> float:
	for step in room.steps:
		if step is HangingSlab and absf(step._middle.z - target.z) < 1.0:
			return step._middle.x
	return target.x


func _face(room: Room, to: Vector3) -> void:
	var way := room.global_basis * to
	_turn_to(rad_to_deg(atan2(-way.x, -way.z)), -18.0, 420.0)


# --- Across a trench in the sea -------------------------------------------------------

func _drift_across(room: DriftRoom) -> void:
	await _wait(3.0)
	var tries := 0
	var falls := 0
	var wants_prize := room.chests.size() > 0 and randf() < 0.5
	while _is_up() and tries < 60:
		tries += 1
		var here := room.to_local(_you())
		if here.z < -room.edge and player.is_on_floor():
			break
		if _is_fighting():
			await _fight()
			continue
		# A run up, right in front of the first one.
		var is_back := absf(here.x) < 6.5 and here.z > room.edge
		if is_back:
			var first: Vector3 = room.steps[0].position
			await _walk_to(room, Vector2(clampf(first.x, -6.0, 6.0), room.edge + 2.6), 0.35, 5.0)
		var is_dry := false
		var next := 0 if is_back else _closest_drifter(room)
		if not is_back and World.flat_distance(room.steps[next].global_position, _you()) < 2.2:
			next += 1 # it's on that one
		var aims_at_prize := false
		while _is_up() and not is_dry:
			var place: Callable
			if aims_at_prize:
				place = func(_when: float) -> Vector3: return Vector3(room._prize_stone.x, 0.0, room._prize_stone.y)
			elif next >= room.steps.size():
				place = func(_when: float) -> Vector3: return Vector3(clampf(room.to_local(_you()).x, -5.0, 5.0), 0.0, -room.edge - 1.6)
			else:
				place = room.steps[next].place_at
			var is_over := await _float_to(room, place, next < room.steps.size() and room.steps[next] is JellyPad)
			if not is_over:
				falls += 1
				await _rest_up()
				break
			if aims_at_prize:
				if player.is_on_floor() and absf(room.to_local(_you()).x - room._prize_stone.x) < 1.6:
					await _use(room, "Open the strongbox", 8.0)
					await _wait(1.0)
				break
			next += 1
			if next > room.steps.size():
				is_dry = true
			elif wants_prize and next < room.steps.size() and absf(room.steps[next - 1].position.z - room._prize_stone.y) < 4.0:
				wants_prize = false
				aims_at_prize = true
	if tries >= 60 and _is_up():
		trouble.append("couldn't get across %s" % room.plan.title)
	if _is_up():
		_story.append("    %d falls" % falls)
	await _wait(0.3)
	while _is_up() and _is_fighting():
		await _fight()


func _closest_drifter(room: DriftRoom) -> int:
	var best := 0
	for i in room.steps.size():
		if World.flat_distance(room.steps[i].global_position, _you()) < World.flat_distance(room.steps[best].global_position, _you()):
			best = i
	return best


## Jumps when it's close enough, and steers all the way. True if it got there.
func _float_to(room: DriftRoom, place: Callable, is_jelly: bool) -> bool:
	var spring := dungeon.powers.spring
	var flight := 2.0 * Player.SEA_JUMP * spring / Player.SEA_GRAVITY
	var fastest := Player.SEA_RUN * dungeon.powers.speed
	var off := Vector3(randfn(0.0, 0.3), 0.0, randfn(0.0, 0.3)) * (1.5 - skill)
	var left := 16.0
	var is_in_air := not player.is_on_floor()
	var is_running := false
	var was := player.velocity.y
	while _is_up() and left > 0.0:
		left -= STEP
		var here := room.to_local(_you())
		if not is_in_air:
			var run_up := maxf(here.z - room.edge - 0.15, 0.0) if here.z > 0.0 else 0.0
			var goal: Vector3 = place.call(dungeon.clock + flight + run_up / fastest) + off
			var to := (goal - here) * FLAT
			_face(room, to)
			if run_up > 0.0 and to.length() - run_up < flight * fastest * 0.84 and (is_running or not _ghost_is_close()):
				is_running = true
				await _frame(room.global_basis * to.normalized(), true)
				continue
			if to.length() < flight * fastest * (0.84 if is_running else 0.62):
				await _frame(room.global_basis * to.normalized(), true, ["jump"])
				is_in_air = true
				was = player.velocity.y
				left = 6.0
				continue
			var ray := _closest_drifter(room)
			var home: Vector3 = room.steps[ray].position - here if room.steps[ray] is Manta and World.flat_distance(room.steps[ray].global_position, _you()) < 2.2 else Vector3.ZERO
			if _ghost_is_close() and here.z > room.edge:
				await _frame(_steer(room, (_you() - dungeon._oddities._ghost.global_position) * FLAT), true)
				continue
			await _frame(room.global_basis * (home * FLAT).normalized() if (home * FLAT).length() > 0.5 else Vector3.ZERO)
			continue
		var seconds := maxf((player.velocity.y + sqrt(maxf(player.velocity.y * player.velocity.y + 2.0 * Player.SEA_GRAVITY * maxf(here.y, 0.0), 0.0))) / Player.SEA_GRAVITY, 0.05)
		var goal: Vector3 = place.call(dungeon.clock + seconds) + off
		var velocity := room.global_basis.inverse() * player.velocity
		var glide := (1.0 - exp(-2.2 * seconds)) / 2.2
		var miss := (goal - here) * FLAT - velocity * FLAT * glide
		_face(room, goal - here)
		await _frame(room.global_basis * miss.normalized() if miss.length() > 0.2 else Vector3.ZERO, miss.length() > 1.2)
		var now := room.to_local(_you())
		if (now - here).length() > 3.0: # it was put back
			return false
		if player.is_on_floor():
			return true
		if player.velocity.y > was + 2.0: # a jellyfish threw it
			return is_jelly
		was = player.velocity.y
	return false


# --- Fighting -------------------------------------------------------------------------

func hold(gear: Gear) -> void:
	if fighter.gear != gear:
		fighter.take(gear)


func _is_fighting() -> bool:
	var room := dungeon.here as Room
	if not room:
		return false
	if not room.is_calm():
		return true
	if room is CrossingRoom: # only the ones on this side of the lava
		var side := signf(room.to_local(_you()).z)
		return room.to_local(_you()).z < -room.edge and room.standing().any(func(guardian: Guardian) -> bool: return signf(room.to_local(guardian.position).z) == side)
	return not room.standing().is_empty()


## Until it's all over in this room.
func _win(room: FightRoom) -> void:
	var middle := Vector2.ZERO
	if room.stage == FightRoom.Stage.QUIET:
		await _walk_to(room, room.plan.doors[0].at - room.plan.doors[0].way * 5.0, 0.8, 8.0)
	if room.stage == FightRoom.Stage.QUIET:
		await _walk_to(room, middle, 1.5, 8.0)
	while _is_up() and room.stage != FightRoom.Stage.WON:
		if _is_fighting():
			await _fight()
		else:
			await _walk_to(room, middle, 1.5, 3.0)
			await _frame()


func _fight() -> void:
	var room := dungeon.here as Room
	var began := clock
	while _is_up() and _is_fighting() and dungeon.here == room:
		if room is BeastRoom and room.stage == FightRoom.Stage.FIGHTING:
			await _fight_a_beast(room)
		else:
			await _fight_a_frame(room)
		if clock - began > 420.0:
			trouble.append("%s took too long: %s" % [room.plan.title, room.standing().map(func(guardian: Guardian) -> String: return "%s %s at %s, %.1f m away and %.1f m up, health %d" % [guardian.foe.title, Guardian.Mood.keys()[guardian.mood], room.spot_of(guardian.position), World.flat_distance(guardian.position, _you()), guardian.position.y - _you().y, guardian.health])])
			give_up = 0.0


func _fight_a_frame(room: Room) -> void:
	var now: Array[Dictionary] = []
	for guardian in dungeon.fight.standing():
		now.append({"who": guardian, "at": guardian.position, "mood": guardian.mood, "foe": guardian.foe, "is_up": guardian.collision_layer != 0})
	_seen.append(now)
	if _seen.size() > LATE + 1:
		_seen.pop_front()
	if _seen.size() < LATE:
		await _frame()
		return
	var then: Array = _seen.front().filter(func(each: Dictionary) -> bool: return is_instance_valid(each.who) and each.who.is_standing())
	_strafe_left -= STEP
	if _strafe_left < 0.0:
		_strafe_left = randf_range(0.6, 1.8)
		_strafe = 1.0 if randf() < 0.5 else -1.0
	_aim_left -= STEP
	if _aim_left < 0.0:
		_aim_left = randf_range(0.2, 0.5)
		_aim_off = Vector2(randfn(0.0, 2.2), randfn(0.0, 1.6))
	_swap_left -= STEP
	var you := _you()
	var target := {}
	var threat := {}
	var best := 999.0
	for each: Dictionary in then:
		var away := World.flat_distance(each.at, you)
		var score := away + (6.0 if not each.is_up else 0.0) - (1.5 if each.foe.shoots and away < 6.0 else 0.0)
		if score < best:
			best = score
			target = each
		if each.mood in [Guardian.Mood.WIND_UP, Guardian.Mood.STRIKE] and away < each.foe.reach + 0.8:
			if threat.is_empty() or away < World.flat_distance(threat.at, you):
				threat = each
	var keys: Array[String] = []
	if _should_jump():
		keys.append("jump")
	# Skull stakes have to be smashed, whoever's coming.
	if room is HallRoom and room.goal == HallRoom.Goal.STAKES and threat.is_empty() and (target.is_empty() or best > 3.4):
		var stake := _next_stake(room)
		if stake:
			await _hit_stake(room, stake, keys)
			return
	if target.is_empty():
		_choose_gun(99.0)
		var home := room.to_global(Vector3.ZERO) - you
		await _frame(_steer(room, home.normalized() * 0.4 if home.length() > 4.0 else Vector3.ZERO), false, keys)
		return
	_choose_gun(World.flat_distance(target.at, you))
	var gear := fighter.gear
	var foe_now: Dictionary = threat if threat else target
	var who: Guardian = foe_now.who
	var at := who.position + Vector3.UP * 1.25 * minf(who.foe.size, 1.3)
	_look_at(at, 330.0, _aim_off)
	var to := (at - player.camera.global_position) * FLAT
	var away := to.length()
	var is_stuck_in := _is_in_danger()
	# Block?
	if threat and not gear.is_gun() and not is_stuck_in:
		var id := who.get_instance_id()
		if not _decided.has(id) or _decided[id].until < clock:
			_decided[id] = {"until": clock + 0.9, "yes": randf() < skill}
		if _decided[id].yes:
			keys.append("block")
			await _frame(Vector3.ZERO, false, keys)
			return
	var way := to.normalized()
	var round_it := ((room.next_step(you, who.position) - you) * FLAT).normalized()
	var side := way.cross(Vector3.UP) * _strafe
	var go := Vector3.ZERO
	var is_fast := is_stuck_in
	if fighter.health < 35.0 and away < 9.0 and not who.foe.is_boss: # too weak? Back off for a bit.
		go = (-way + side * 0.5).normalized()
		is_fast = true
	elif gear.is_gun():
		var aim := rad_to_deg(player.look_direction().angle_to(at - player.camera.global_position))
		if player.hands.can_fire() and aim < 4.0 and away < (12.0 if gear.balls > 1 else 25.0) and not fighter._look_for(player.camera.global_position, at):
			keys.append("fire")
		if away < 5.0:
			go = -way
		elif fighter._look_for(player.camera.global_position, at):
			go = round_it
	elif away < gear.reach + dungeon.powers.reach + 0.1:
		keys.append("fire")
		if away > 1.5:
			go = way * 0.6
	else:
		go = round_it
		is_fast = away > 5.0
	if who.foe.shoots and away > 4.0:
		go = (go + side).normalized()
	await _frame(_steer(room, go), is_fast, keys)


var _sidestep := Vector3.ZERO
var _sees := {} # whether it notices a blow that's coming

func _fight_a_beast(room: BeastRoom) -> void:
	_swap_left -= STEP
	_strafe_left -= STEP
	if _strafe_left < 0.0:
		_strafe_left = randf_range(0.6, 1.8)
		_strafe = 1.0 if randf() < 0.5 else -1.0
	var you := _you()
	var keys: Array[String] = []
	var go := Vector3.ZERO
	var target: Beast = null
	var is_open := true
	if room is KrakenRoom:
		target = room.beast if room.is_down else null
		for arm: Tentacle in room.arms:
			if not arm.is_there():
				continue
			if not room.is_down and (not target or World.flat_distance(arm.global_position, you) < World.flat_distance(target.global_position, you)):
				target = arm
			for soon: float in [0.15, 0.3, 0.45, 0.6]:
				if not arm.hurts(you, soon):
					continue
				var blow := [arm, arm.doing, snappedf(clock - arm._time, 0.1)]
				if not _sees.has(blow):
					_sees[blow] = randf() < lerpf(0.55, 0.97, skill)
				if not _sees[blow]:
					continue
				if arm.doing == Tentacle.Doing.SWEEPING:
					if soon <= 0.3 and player.is_on_floor():
						keys.append("jump")
				else:
					var side := Vector3(cos(arm._way), 0.0, -sin(arm._way))
					go = side * (1.0 if (you - arm.global_position).dot(side) > 0.0 else -1.0)
	elif room is AnglerRoom:
		var fish: Angler = room.fish
		target = fish
		is_open = fish.doing in [Angler.Doing.STUNNED, Angler.Doing.TIRED]
		if fish.doing in [Angler.Doing.AIMING, Angler.Doing.CHARGING]:
			var blow := [fish, snappedf(clock - fish._time if fish.doing == Angler.Doing.AIMING else 0.0, 0.1)]
			if fish.doing == Angler.Doing.AIMING and not _sees.has(blow):
				_sees[blow] = randf() < lerpf(0.5, 0.97, skill)
				_sidestep = Vector3.ZERO
				var side := room.global_basis * fish.ahead().cross(Vector3.UP)
				var off := (you - room.to_global(fish._start)).dot(side)
				if absf(off) < 3.0 and _sees[blow]:
					_sidestep = side * (1.0 if off > 0.0 else -1.0)
			if fish._time > 0.25 or fish.doing == Angler.Doing.CHARGING:
				go = _sidestep
				var off := (you - room.to_global(fish._start)).dot(_sidestep)
				if off > 3.0:
					go = Vector3.ZERO
		elif not is_open: # in front of a rock
			var fish_at := Vector2(fish.position.x, fish.position.z)
			var here := room.spot_of(you)
			var best: Vector2 = room.rocks[0]
			for rock in room.rocks:
				if rock.distance_to(here) < best.distance_to(here):
					best = rock
			go = (room.to_global(room.on_floor(best + (fish_at - best).normalized() * 3.4)) - you) * FLAT
			go = go.normalized() if go.length() > 0.7 else Vector3.ZERO
	var close := dungeon.fight.standing().filter(func(guardian: Guardian) -> bool: return World.flat_distance(guardian.position, you) < 5.0)
	if go == Vector3.ZERO and not close.is_empty() and not (is_open and target and World.flat_distance(target.heart(), you) < 3.5):
		await _fight_a_frame(room)
		return
	if not target:
		await _frame(_steer(room, go), false, keys)
		return
	var at := target.heart()
	var to := (at - player.camera.global_position) * FLAT
	var away := to.length()
	_choose_gun(away)
	_look_at(at, 330.0, _aim_off)
	var gear := fighter.gear
	var round_it := ((room.next_step(you, target.global_position) - you) * FLAT).normalized()
	var is_dodging: bool = go != Vector3.ZERO and not (room is AnglerRoom and not is_open and target.doing not in [Angler.Doing.AIMING, Angler.Doing.CHARGING])
	if gear.is_gun():
		if player.hands.can_fire() and target.softness > 0.3 and rad_to_deg(player.look_direction().angle_to(at - player.camera.global_position)) < 5.0 and away < 25.0:
			keys.append("fire")
		if not is_dodging and is_open and away > 6.0:
			go = round_it
	elif (at - player.camera.global_position).length() < gear.reach + dungeon.powers.reach + target.radius:
		keys.append("fire")
	elif not is_dodging and is_open:
		go = to.normalized() if away < 3.5 else round_it
	await _frame(_steer(room, go), is_dodging or away > 4.0, keys)


## Fires every loaded gun first, then gets the blade out, and reloads when nobody's close.
func _choose_gun(away: float) -> void:
	if kit.size() < 2 or _swap_left > 0.0:
		if fighter.gear not in kit:
			hold(kit[0])
		return
	var want := kit[0]
	for gear: Gear in kit.slice(1):
		var is_loaded := _is_loaded(gear)
		if is_loaded and away > 3.0 and away < 30.0 or not is_loaded and away > 12.0 and want == kit[0]:
			want = gear
	if fighter.gear != want:
		hold(want)
		_swap_left = 0.35


func _is_loaded(gun: Gear) -> bool:
	if fighter.gear == gun:
		return player.hands.reloading == 0.0
	return (player.hands._put_away.get(gun.item, Vector2.ZERO) as Vector2).x == 0.0


func _next_stake(room: HallRoom) -> SkullStake:
	var best: SkullStake = null
	for stake in room._stakes:
		if not stake.is_broken and (not best or World.flat_distance(stake.global_position, _you()) < World.flat_distance(best.global_position, _you())):
			best = stake
	return best


func _hit_stake(room: Room, stake: SkullStake, keys: Array[String]) -> void:
	hold(kit[0])
	var away := World.flat_distance(stake.global_position, _you())
	_look_at(stake.heart(), 330.0)
	if away < kit[0].reach - 0.3:
		keys.append("fire")
		await _frame(_steer(room, Vector3.ZERO), false, keys)
	else:
		await _frame(_steer(room, ((room.next_step(_you(), stake.global_position) - _you()) * FLAT).normalized()), away > 5.0, keys)


## Everything on the floor that's about to go up: where, how wide, and how long it's got.
func _dangers() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for each in dungeon.fight.get_children():
		if each is Blast and each._time > NOTICES and each.damage > 0.0:
			list.append({"at": each.global_position, "radius": each.radius, "left": each.warning - each._time})
		elif each is Bomb and each._time > NOTICES:
			list.append({"at": each.goal, "radius": Bomb.RADIUS, "left": Bomb.FLIGHT + each._fuse - each._time})
	var room := dungeon.here as Room
	if room:
		for keg in room._kegs:
			if is_instance_valid(keg) and keg.is_broken and not keg.is_queued_for_deletion():
				list.append({"at": keg.global_position, "radius": Keg.RADIUS, "left": keg._fuse})
	if dungeon._oddities and dungeon._oddities._ghost and dungeon._oddities._ghost._away <= 0.0:
		list.append({"at": dungeon._oddities._ghost.global_position, "radius": 2.4, "left": 0.6})
	return list


func _is_in_danger() -> bool:
	return _dangers().any(func(circle: Dictionary) -> bool: return World.flat_distance(circle.at, _you()) < circle.radius + 0.2)


## The way it wants to go, but not into fire, lava or a wall.
func _steer(room: Room, wanted: Vector3) -> Vector3:
	var you := _you()
	var dangers := _dangers()
	var best := Vector3.ZERO
	var best_score := -INF
	for i in 17:
		var way := Vector3.ZERO if i == 16 else Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0)
		var score := way.dot(wanted) * 1.2 - (0.1 if i < 16 else 0.0)
		for ahead: float in [0.7, 1.5, 2.6]:
			var there := you + way * ahead
			if not room.can_stand(there) and i < 16:
				score -= 1.6 / ahead
			for circle in dangers:
				var inside: float = circle.radius + 0.35 - World.flat_distance(circle.at, there)
				if inside > 0.0:
					score -= 1.2 + inside
		if score > best_score:
			best_score = score
			best = way
	return best


## Jumps over rings of fire, if it's paying attention.
func _should_jump() -> bool:
	for each in dungeon.fight.get_children():
		if each is not Shockwave or each._has_hit:
			continue
		var ring: Shockwave = each
		var soon := ring.seconds_to(World.flat_distance(ring.global_position, _you()))
		if soon < -0.05 or soon > 0.36:
			continue
		var id := ring.get_instance_id()
		if not _jumped_at.has(id):
			_jumped_at[id] = randf() < lerpf(0.5, 1.0, skill)
		return _jumped_at[id] and player.is_on_floor()
	return false
