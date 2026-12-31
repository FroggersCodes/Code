extends Node3D
## Runs the game: spawning at a village, sailing, walking about, and sinking.

enum State { CHOOSING, PLAYING, SINKING }

const SINKING_SECONDS := 4.0
const MOORING_RANGE := 45.0
const MOORING_SPEED := 6.5
const MOST_ROBBED := 50 # gold you can lose when skeletons knock you out
const DUSK := 18.6 # when they wake you up at the inn, if you want to see the night
const MORNING := 6.7
const LOST_INTEREST := 90.0 # the iron door shuts again once you're this far away
const SEEN_BURNING := 700.0

@export var first_ship: ShipType
## What a new captain can hold.
@export var first_gear: Array[Gear] = []
## Where your progress is kept.
@export var save_file := "user://captain.tres"
## Hull lost when you hit a rock or a ship, for every metre per second you were going.
@export var rock_damage := 2.2

var state := State.CHOOSING
var captain: Captain
var moored_at: Village

var _orbit := 0.6
var _rock_cooldown := 0.0
var _hint_cooldown := 0.0
var _knows_cannons := false
var _knows_swords := false
var _knows_mending := false
var _lookout_rest := 8.0 # seconds until your crew calls out again
var _action := Callable() # what pressing E does right now
var _sail_input := 0.0 # what your crew's doing with the sails
var _gold_before := 0
var _spot: Spot # the thing on land it does it to
var _held := 0.0 # seconds you've held E
var _beds: Array[Spot] = []
var _page_closed := -1 # the frame you put away something you were reading

@onready var weather: Weather = $Weather
@onready var ocean: Ocean = $Ocean
@onready var world: World = $World
@onready var grass: Grass = $Grass
@onready var graphics: Graphics = $Graphics
@onready var ship: Ship = $Ship
@onready var gangplank: MeshInstance3D = $Gangplank
@onready var flotsam: Flotsam = $Flotsam
@onready var discoveries: Discoveries = $Discoveries
@onready var battle: Battle = $Battle
@onready var gunner: Gunner = $Gunner
@onready var carpenter: Carpenter = $Carpenter
@onready var fighter: Fighter = $Fighter
@onready var ambush: Ambush = $Ambush
@onready var dungeon: Dungeon = $Dungeon
@onready var skeletons: SkeletonFleet = $SkeletonFleet
@onready var merchants: Merchants = $Merchants
@onready var folk: Folk = $Folk
@onready var wildlife: Wildlife = $Wildlife
@onready var sounds: Sounds = $Sounds
@onready var player: Player = $Player
@onready var menu_camera: Camera3D = $MenuCamera
@onready var hud: Hud = $UI/Hud
@onready var item_wheel: ItemWheel = $UI/ItemWheel
@onready var spawn_menu: SpawnMenu = $UI/SpawnMenu
@onready var market: Market = $UI/Market
@onready var map_shop: MapShop = $UI/MapShop
@onready var armory: Armory = $UI/Armory
@onready var shipyard: Shipyard = $UI/Shipyard
@onready var shops: Array[Shop] = [market, map_shop, armory, shipyard]
@onready var pause_menu: PauseMenu = $UI/PauseMenu
@onready var map_screen: MapScreen = $UI/MapScreen
@onready var dungeon_map: DungeonMap = $UI/DungeonMap
@onready var trip_report: TripReport = $UI/TripReport
@onready var ledger: Ledger = $UI/Ledger
@onready var curtain: ColorRect = $UI/Curtain


func _ready() -> void:
	captain = Captain.load_or_start(save_file, first_ship, first_gear)
	world.check_scrolls(captain.scrolls)
	ocean.surround(world)
	flotsam.set_up(world)
	player.set_up(ship, ocean)
	gunner.set_up(captain)
	carpenter.set_up(ship, captain)
	fighter.set_up(player, captain, hud)
	item_wheel.set_up(fighter.everything, captain)
	ambush.set_up(player, fighter, hud)
	ambush.set_up_on(world)
	dungeon.set_up(weather, player, fighter, hud)
	discoveries.set_up(world, player, hud, captain)
	skeletons.is_wanted = func(delve: Delve) -> bool: return captain.scroll_to(delve) == null
	skeletons.set_up(world, weather)
	merchants.set_up(world, weather)
	folk.set_up(world)
	wildlife.set_up(world)
	_refit()
	_connect_sounds()
	var plank := MeshMaker.new()
	for x: float in [-0.22, 0.22]:
		plank.use(Surface.WOOD, Buildings.PLANK).box(Vector3(x, 0.0, 0.0), Vector3(0.42, 0.07, 1.0), 0.008)
	gangplank.mesh = plank.build()
	for village in villages():
		_add_shop(village, village.trader_spot, "Talk to the trader", _open_market.bind(village))
		_add_shop(village, village.map_spot, "Talk to the map seller", _open_map_shop)
		_add_shop(village, village.smith_spot, "Talk to the smith", _open_armory)
		_add_shop(village, village.shipwright_spot, "Talk to the shipwright", _open_shipyard.bind(village))
		_beds.append(Spot.make("Rest", village.doors[0] + Vector3.UP, _rest, 2.4))
		village.add_child(_beds[-1])
	for gate: ForgeGate in get_tree().get_nodes_in_group("gates"):
		gate.knocked.connect(_knock.bind(gate))
		gate.entered.connect(enter_dungeon)
	for yard: BoneYard in get_tree().get_nodes_in_group("bone_yards"):
		yard.ledger_read.connect(_read_ledger)

	item_wheel.picked.connect(fighter.take)
	item_wheel.swapped.connect(fighter.swap)
	flotsam.taken.connect(_on_loot_taken)
	flotsam.no_room.connect(func(loot: Loot) -> void:
		_hint("You've no room for more %s." % loot.supply.many if loot.supply else "Your hold is full. Sell your cargo in a village."))
	discoveries.changed.connect(_save)
	discoveries.disturbed.connect(ambush.begin)
	discoveries.heard.connect(captain.hear_of)
	ambush.began.connect(_on_ambush)
	fighter.fell.connect(_black_out)
	dungeon.leaving.connect(_leave_dungeon)
	battle.hit.connect(_on_ship_hit)
	battle.ripped.connect(_on_sail_ripped)
	gunner.ran_low.connect(func(left: int) -> void:
		hud.say("Only %s left." % Captain.CANNONBALLS.count(left) if left > 0 else "That was the last cannonball.", Hud.BAD, 3.0))
	gunner.ran_out.connect(func() -> void:
		hud.say("You're out of cannonballs. Traders sell them, and some islands have old guns.", Hud.BAD, 4.0))
	carpenter.finished.connect(func(report: String) -> void: hud.say(report, Hud.PLAIN, 3.0))
	fighter.chopped.connect(discoveries.chop)
	weather.storm_coming.connect(func() -> void: if not dungeon.is_on: hud.say("Dark clouds are rolling in. There's a storm coming.", Hud.PLAIN, 4.0))
	skeletons.noticed_you.connect(_on_noticed)
	skeletons.sunk.connect(_on_skeleton_ship_sunk)
	skeletons.rose.connect(_on_ship_rose)
	skeletons.went_under.connect(func(enemy: SkeletonShip) -> void:
		if state == State.PLAYING and not dungeon.is_on and enemy.distance_to(player.global_position) < 400.0:
			hud.say("The sun's coming up. %s goes back under the sea." % enemy.patrol.title, Hud.PLAIN, 4.0))
	merchants.called_for_help.connect(func(other: MerchantShip) -> void:
		if state == State.PLAYING and player.is_aboard() and moored_at == null and ship.distance_to(other.position) < 330.0:
			hud.say("A merchant is under attack! Help them and they'll pay you.", Hud.GOLD, 4.5))
	merchants.hailed.connect(func(_ship: MerchantShip) -> void:
		_hint(["\"Ahoy there!\"", "\"Fair winds, captain!\"", "\"Mind the skeletons!\""].pick_random()))
	spawn_menu.spawned.connect(spawn_at)
	shipyard.ship_changed.connect(_refit)
	map_shop.changed.connect(discoveries.refresh)
	for shop in shops:
		shop.changed.connect(_save)
		shop.closed.connect(_resume_playing)
	for page: PaperScreen in [map_screen, dungeon_map, trip_report, ledger]:
		page.closed.connect(func() -> void:
			pause_menu.allowed = true
			_page_closed = Engine.get_process_frames())
	pause_menu.respawn_pressed.connect(open_spawn_menu)
	graphics.struggling.connect(func() -> void:
		hud.say("The game's running slowly. Press Esc to turn the graphics down.", Hud.PLAIN, 8.0))
	open_spawn_menu()


func _add_shop(village: Village, shop: Transform3D, prompt: String, open: Callable) -> void:
	var spot := Spot.make(prompt, shop.origin, open, 3.8)
	spot.pull = 3.0 # so that customers don't get in the way
	village.add_child(spot)


func _connect_sounds() -> void:
	sounds.set_up()
	_gold_before = captain.gold
	weather.thunder.connect(sounds.thunder)
	weather.storm_coming.connect(sounds.thunder.bind(2000.0))
	battle.fired.connect(func(where: Vector3) -> void: sounds.play_at("cannon", where))
	battle.splashed.connect(func(where: Vector3) -> void: sounds.play_at("splash", where, 1.0, 0.8))
	battle.hit.connect(func(_target: Ship, where: Vector3, _shooter: Ship) -> void: sounds.play_at("wood", where))
	battle.ripped.connect(func(_target: Ship, where: Vector3) -> void: sounds.play_at("rip", where))
	gunner.loaded.connect(func() -> void: sounds.play("reload"))
	gunner.ran_out.connect(func() -> void: sounds.play("click", 1.0, 0.6))
	ship.hammered.connect(func(where: Vector3) -> void: sounds.play_at("hammer", where))
	pause_menu.volume_moved.connect(sounds.sample)
	skeletons.noticed_you.connect(func(enemy: SkeletonShip) -> void: sounds.play_at("horn", enemy.position))
	skeletons.sunk.connect(func(enemy: SkeletonShip) -> void: sounds.play_at("sinking", enemy.position))
	skeletons.went_under.connect(func(enemy: SkeletonShip) -> void: sounds.play_at("sinking", enemy.position, 0.7, 0.8))
	skeletons.rose.connect(func(enemy: SkeletonShip) -> void:
		sounds.play_at("rumble", enemy.position)
		sounds.play_at("horn", enemy.position, 1.0, 0.55))
	merchants.sunk.connect(func(lost: MerchantShip) -> void: sounds.play_at("sinking", lost.position))
	wildlife.splashed.connect(func(where: Vector3) -> void: sounds.play_at("splash", where, 0.5, 1.3))
	wildlife.blew.connect(func(where: Vector3) -> void: sounds.play_at("whale", where))
	flotsam.taken.connect(func(_loot: Loot) -> void: sounds.play("pickup"))
	discoveries.picked_up.connect(func(find: Find) -> void: sounds.play(find.supply.sound if find.supply else "pickup"))
	discoveries.found_treasure.connect(func() -> void: sounds.play("treasure"))
	discoveries.hit_chest.connect(func(where: Vector3) -> void: sounds.play_at("chop", where, 1.0, 0.75))
	discoveries.burnt.connect(func() -> void: sounds.play("sizzle"))
	player.splashed.connect(func() -> void: sounds.play("splash"))
	player.dug.connect(func() -> void: sounds.play("dig"))
	player.footstep.connect(_on_footstep)
	item_wheel.moved.connect(func() -> void: sounds.play("click", 0.5, 1.4))
	fighter.changed.connect(func() -> void: sounds.play("equip"))
	fighter.swung.connect(func() -> void: sounds.play("swing", 1.0, 0.7 / fighter.gear.seconds))
	fighter.shot.connect(func(gun: Gear) -> void: sounds.play("blast" if gun.balls > 1 else "pistol"))
	fighter.thudded.connect(func(where: Vector3) -> void: sounds.play_at("thud", where))
	fighter.chopped.connect(func(where: Vector3) -> void: sounds.play_at("chop", where))
	fighter.cracked.connect(func(where: Vector3) -> void: sounds.play_at("crack", where))
	fighter.parried.connect(func(where: Vector3) -> void: sounds.play_at("clash", where))
	fighter.hurt.connect(func() -> void: sounds.play("hurt"))
	ambush.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	dungeon.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	dungeon.dug_out.connect(sounds.add_room)
	fighter.warded.connect(func() -> void: sounds.play("chime", 0.7, 1.6))
	fighter.saved.connect(func() -> void:
		sounds.play("power")
		hud.say("Not yet, says the mountain. You get back up.", Hud.GOLD, 4.0))
	for local: Local in folk.everyone():
		if local.person.kind in [Person.Kind.SHIPWRIGHT, Person.Kind.SMITH]:
			var title := "hammer" if local.person.kind == Person.Kind.SHIPWRIGHT else "anvil"
			local.person.struck.connect(func() -> void: sounds.play_at(title, local.global_position + Vector3.UP))


func _on_footstep() -> void:
	var feet := player.global_position
	if dungeon.is_on:
		sounds.play("step_wood" if dungeon.is_on_wood(feet) else "step_stone")
		return
	var on_pier := villages().any(func(village: Village) -> bool: return village.is_on_pier(feet, 0.0))
	if player.is_aboard() or on_pier:
		sounds.play("step_wood")
	else:
		sounds.play("step_water" if ocean.height_at(feet) > feet.y + 0.1 else "step_sand")


func villages() -> Array[Village]:
	var list: Array[Village] = []
	list.assign(get_tree().get_nodes_in_group("villages"))
	return list


func _save() -> void:
	captain.save(save_file)


## Makes your ship match what you've bought.
func _refit() -> void:
	ship.hull_level = captain.upgrades.hull
	ship.sail_level = captain.upgrades.sails
	ship.gun_level = captain.upgrades.guns
	ship.refit(captain.ship, captain.paint, captain.cloth)
	if moored_at:
		ship.place(moored_at.berth(ship.type), moored_at.berth_heading())
		ship.anchored = true


func _process(delta: float) -> void:
	delta = minf(delta, 0.1) # don't leap ahead after a stutter
	ocean.advance(delta)
	weather.update(get_viewport().get_camera_3d().global_position, state == State.PLAYING, delta)
	match state:
		State.PLAYING:
			_sail(delta)
		State.SINKING:
			ship.sink(delta)
	ship.float_on(ocean, delta)
	# They only chase you while you're alive and aboard, and merchants while you're there to see it.
	var targets := merchants.ships().filter(func(other: Ship) -> bool: return other.distance_to(player.global_position) < 450.0)
	if state == State.PLAYING and player.is_aboard() and moored_at == null:
		targets.append(ship)
	skeletons.update(targets, world, ocean, battle, flotsam, delta)
	merchants.update(ship if state == State.PLAYING else null, skeletons, battle, flotsam, world, ocean, delta)
	var ships: Array[Ship] = [ship]
	ships.append_array(skeletons.ships())
	ships.append_array(merchants.ships())
	for enemy in skeletons.ships():
		for merchant in merchants.ships():
			Ship.push_apart(enemy, merchant)
	for each in ships:
		each.model.set_wind(weather.wind)
	battle.update(ships, world, ocean, delta)
	if state == State.PLAYING and dungeon.is_on:
		_explore(delta)
	elif state == State.PLAYING:
		_update_gangplank()
		player.update(delta)
		if player.is_aboard():
			ship.make_way(ship.to_local(player.global_position), delta)
		carpenter.update(player.is_aboard() and not player.frozen, delta)
		gunner.is_distracted = carpenter.is_busy
		gunner.update(player, ship, skeletons.ships(), battle, hud, delta)
		fighter.update(_spot != null and _spot.shovel, delta)
		ambush.update(delta)
		discoveries.update(delta)
		_mind_the_gates(delta)
		folk.update(player, delta)
		wildlife.update(player, ship, ocean, delta)
		_update_action(delta)
		_update_hud()
		graphics.watch()
		if ship.hull <= 0.0:
			_go_down()
	weather.curse = move_toward(weather.curse, ambush.threat.curse if ambush.is_on() else 0.0, delta * 0.4)
	item_wheel.allowed = state == State.PLAYING and not player.frozen
	if menu_camera.current:
		_circle_ship(delta)
	var hunter := skeletons.hunter(ship)
	var hunted := state == State.PLAYING and player.is_aboard() and hunter != null and hunter.distance_to(ship.position) < 300.0
	if dungeon.is_on:
		sounds.update_below(dungeon.busy != null, delta)
	else:
		sounds.update(weather, ship, player, world, wildlife, state == State.PLAYING, hunted or ambush.is_on(), delta)
	if captain.gold > _gold_before:
		sounds.play("coins")
	_gold_before = captain.gold
	var eye := get_viewport().get_camera_3d().global_position
	ocean.follow(eye)
	ocean.show_ships(ships, eye)
	ocean.show_rocks(world.rocks, eye)
	grass.follow(eye, world.nearest_island(eye))


# --- Spawning -------------------------------------------------------------------------

func open_spawn_menu(news := "") -> void:
	state = State.CHOOSING
	if dungeon.is_on:
		_come_out()
	hud.hide()
	for shop in shops:
		shop.hide()
	pause_menu.allowed = false
	player.hide()
	ambush.stop()
	fighter.recover()
	flotsam.clear()
	menu_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Anywhere but the last village you were at.
	var village: Village = villages().filter(func(any: Village) -> bool: return any.island.display_name != captain.home).pick_random()
	moored_at = village
	ship.place(village.berth(ship.type), village.berth_heading())
	_orbit = village.berth_heading() + 0.7
	spawn_menu.open(village, news)


func spawn_at(village: Village) -> void:
	spawn_menu.hide()
	state = State.PLAYING
	_tie_up(village)
	player.show()
	player.frozen = false
	player.has_fallen = false
	player.camera.make_current()
	pause_menu.allowed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.begin()
	hud.say(village.island.display_name, Hud.GOLD, 3.0)
	hud.explain("WASD to walk, Shift to run, Space to jump, E to use things, M for your map.\nHold Q to choose your sword, torch or shovel. Left click swings it, right click blocks.\nThe map seller in the village knows where treasure is buried.", 16.0)


## Puts the ship in its berth and you on the pier next to it.
func _tie_up(village: Village) -> void:
	moored_at = village
	captain.home = village.island.display_name
	ship.place(village.berth(ship.type), village.berth_heading())
	ship.anchored = true
	carpenter.stop()
	captain.top_up()
	sounds.play("bell")
	_save()
	player.go_ashore(village.arrival(ship.type), rad_to_deg(village.island.global_rotation.y))


## Fades out, does something, and fades back in. `after` happens once you can see again.
func _behind_curtain(change: Callable, after := Callable()) -> void:
	player.frozen = true
	var tween := create_tween()
	tween.tween_property(curtain, "modulate:a", 1.0, 0.35)
	tween.tween_callback(change)
	tween.tween_interval(0.15)
	tween.tween_property(curtain, "modulate:a", 0.0, 0.45)
	tween.parallel().tween_callback(func() -> void: player.frozen = false)
	if after:
		tween.tween_callback(after)


# --- Fighting -------------------------------------------------------------------------

func _on_ambush(_threat: Threat) -> void:
	if not _knows_swords:
		_knows_swords = true
		hud.explain("Click to swing, and hold right click to block. Block just before they hit you\nand they'll lose their balance. If it's too much, run away and come back later.", 12.0)


## You're out of health. You wake up on your ship, with a bit less gold.
func _black_out() -> void:
	player.frozen = true
	player.has_fallen = true
	pause_menu.allowed = false
	ambush.celebrate()
	dungeon.fight.celebrate()
	await get_tree().create_timer(1.6, false).timeout
	if state != State.PLAYING:
		return
	if dungeon.is_on:
		_behind_curtain(func() -> void:
			var lost := dungeon.haul.describe()
			player.has_fallen = false
			fighter.recover()
			_come_out()
			pause_menu.allowed = true
			hud.say("You wake up outside the iron door.%s" % (" The mountain kept %s." % lost if lost != "" else ""), Hud.BAD, 7.0))
		return
	_behind_curtain(func() -> void:
		var lost := mini(int(captain.gold * 0.1), MOST_ROBBED)
		captain.gold -= lost
		_gold_before = captain.gold
		_save()
		player.has_fallen = false
		player.board(ship.model.eye + Vector3(0.0, 0.0, -1.5))
		ambush.stop()
		fighter.recover()
		pause_menu.allowed = true
		hud.say("You wake up on your ship.%s" % (" %d gold is missing." % lost if lost > 0 else ""), Hud.BAD, 5.0))


# --- Under the mountain ---------------------------------------------------------------

## Knocking only works if you've got the right scroll on you.
func _knock(gate: ForgeGate) -> void:
	sounds.play_at("clang", gate.global_position)
	var scroll := captain.scroll_to(gate.delve)
	if scroll:
		dungeon.prepare(scroll.number, null, gate.delve)
		gate.open()
		sounds.play("power", 0.8)
		sounds.play_at("grind", gate.global_position)
		sounds.play_at("rumble", gate.global_position)
		player.shake(0.35)
		hud.say("%s flares up, and the door starts to roll." % gate.delve.scroll_title, Hud.GOLD, 5.0)
		return
	captain.hear_of(gate.delve)
	_save()
	hud.explain("Scratched into the iron: \"%s opens me. She who burns has it. She sails at night.\"" % gate.delve.scroll_title, 12.0)
	await get_tree().create_timer(1.3, false).timeout
	for i in 3: # something on the other side
		sounds.play_at("thud", gate.global_position + Vector3.UP, 1.0, 0.6)
		await get_tree().create_timer(0.45, false).timeout
	if state == State.PLAYING and not dungeon.is_on:
		hud.say("Something knocks back.", Hud.PLAIN, 3.0)


## Digs while an iron door opens, and shuts it again if you walk away.
func _mind_the_gates(delta: float) -> void:
	for gate: ForgeGate in get_tree().get_nodes_in_group("gates"):
		if not gate.is_open:
			continue
		dungeon.update(delta)
		if gate.global_position.distance_to(player.global_position) > LOST_INTEREST:
			gate.close()
			dungeon.clear()
		elif not player.frozen and not player.is_aboard():
			gate.check(player.global_position)


func _read_ledger() -> void:
	pause_menu.allowed = false
	sounds.play("paper")
	for gate: ForgeGate in get_tree().get_nodes_in_group("gates"):
		captain.hear_of(gate.delve)
	_save()
	ledger.open()


## Goes in through the iron door. The dungeon has to have been prepared.
func enter_dungeon() -> void:
	dungeon.finish()
	ambush.stop()
	_behind_curtain(func() -> void:
		hud.hush()
		_show_world(false)
		dungeon.enter()
		hud.show_trip(dungeon))


## One frame of being down there.
func _explore(delta: float) -> void:
	player.update(delta)
	fighter.update(false, delta)
	dungeon.update(delta)
	_update_action(delta)
	_update_trip_hud()
	graphics.watch()


func _update_trip_hud() -> void:
	hud.show_ship(ship, false)
	hud.show_mending(carpenter)
	hud.show_enemy(null)
	hud.show_health(fighter.health, true)
	var marks := dungeon.compass_marks()
	hud.compass.point(player.global_position, _bearing(), marks)


## Everything outside the mountain. It carries on without you, but you can't see it from in there.
func _show_world(is_seen: bool) -> void:
	for each: Node3D in [world, ocean, grass, ship, gangplank, flotsam, discoveries, battle, ambush, skeletons, merchants, folk, wildlife]:
		each.visible = is_seen


## Back out into the daylight, with whatever's in your sack.
func _leave_dungeon() -> void:
	if player.frozen:
		return # you're on your way already
	var haul := dungeon.haul
	var delve := dungeon.delve
	if haul.is_empty():
		_behind_curtain(func() -> void:
			_come_out()
			hud.say("You leave with nothing, but %s still glows." % _in_a_sentence(delve.scroll_title), Hud.PLAIN, 5.0))
		return
	var sold := 0
	for good in haul.goods:
		if captain.hold_used() < captain.hold_size():
			captain.stow(good)
		else:
			sold += good.value
	for gear in haul.gear:
		if gear not in captain.gear:
			captain.gear.append(gear)
	captain.gold += haul.gold + sold
	captain.trips += 1
	captain.dungeon_scrolls.erase(captain.scroll_to(delve))
	_behind_curtain(func() -> void:
		_come_out()
		_save(), func() -> void:
		pause_menu.allowed = false
		sounds.play("treasure")
		trip_report.open(haul, sold, "%s has burned away. Somebody out at sea has another." % delve.scroll_title))


## "The Ember Scroll" is "the Ember Scroll" when it isn't at the start.
func _in_a_sentence(title: String) -> String:
	return title.replace("The ", "the ")


## Puts you down in front of the iron door. If you still have the scroll, it leads somewhere else now.
func _come_out() -> void:
	var delve := dungeon.delve
	dungeon.leave()
	_show_world(true)
	var scroll := captain.scroll_to(delve)
	if scroll:
		scroll.move_the_tunnels()
		_save()
	for gate: ForgeGate in get_tree().get_nodes_in_group("gates"):
		gate.close()
		if gate.delve == delve:
			player.go_ashore(gate.to_global(Vector3(0.0, 0.3, 2.0)), rad_to_deg(gate.global_rotation.y) + 180.0)


# --- Resting --------------------------------------------------------------------------

## At the inn, until it gets dark or until it's light again.
func _rest() -> void:
	var is_early := _is_early()
	_behind_curtain(func() -> void:
		weather.hour = DUSK if is_early else MORNING
		fighter.recover()
		sounds.play("bell")
		hud.say("They wake you as the sun goes down." if is_early else "You wake up to the smell of bread.", Hud.GOLD, 4.0))


func _is_early() -> bool:
	return weather.hour > MORNING - 0.5 and weather.hour < DUSK


## For the bottom of your sea chart.
func _how_long_until_night() -> String:
	var is_day := weather.is_day()
	var left := fposmod((Weather.SUNSET if is_day else Weather.SUNRISE) - weather.hour, 24.0)
	var minutes := ceili(left * (weather.day_minutes / (Weather.SUNSET - Weather.SUNRISE) if is_day else weather.night_minutes / (24.0 - Weather.SUNSET + Weather.SUNRISE)))
	return "It gets %s in about %d minute%s." % ["dark" if is_day else "light", minutes, "" if minutes == 1 else "s"]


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
	ship.wind_help = _edge_of_the_map() * (1.25 if discoveries.gift_of_wind > 0.0 else weather.push(ship))
	if sail_input != _sail_input and sail_input != 0.0 and ship.sails != (1.0 if sail_input > 0.0 else 0.0):
		sounds.play_at("sails", ship.to_global(Vector3(0.0, ship.type.mast_height * 0.4, 0.0)))
	_sail_input = sail_input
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
	for other in skeletons.ships():
		impact = Ship.push_apart(ship, other)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			_rock_cooldown = 1.0
			other.hurt(impact * rock_damage, ship)
			damage_ship(ceilf(impact * rock_damage * 0.6), clampf(impact / 8.0, 0.2, 1.2))
			hud.say("You rammed them!", Hud.PLAIN)
	for other in merchants.ships():
		impact = Ship.push_apart(ship, other)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			_rock_cooldown = 1.0
			damage_ship(ceilf(impact * rock_damage * 0.6), clampf(impact / 8.0, 0.2, 1.2))
			hud.say("\"Watch where you're going!\"", Hud.PLAIN)
	flotsam.update(ship, ocean, captain, delta)
	_keep_a_lookout(delta)


## Your crew shouts when something's floating nearby.
func _keep_a_lookout(delta: float) -> void:
	_lookout_rest -= delta
	if _lookout_rest > 0.0 or not player.is_aboard() or skeletons.hunter(ship):
		return
	var item := flotsam.spotted(ship.position)
	if not item:
		return
	_lookout_rest = 30.0
	var angle := rad_to_deg(ship.forward().signed_angle_to(item.position - ship.position, Vector3.DOWN))
	var where := "dead ahead" if absf(angle) < 25.0 else "behind us" if absf(angle) > 135.0 else "off to the right" if angle > 0.0 else "off to the left"
	hud.say("\"Something floating, %s!\"" % where, Hud.PLAIN, 3.5)


func damage_ship(damage: float, jolt: float) -> void:
	ship.hurt(damage)
	sounds.play("wood", clampf(jolt, 0.4, 1.0), 0.8)
	_feel_a_hit(jolt)


func _feel_a_hit(jolt: float) -> void:
	if player.is_aboard():
		player.shake(jolt)
		hud.flash()


func _on_ship_hit(target: Ship, _where: Vector3, shooter: Ship) -> void:
	if target == ship:
		_feel_a_hit(0.4)
		_explain_mending()
	elif target is MerchantShip and shooter == ship:
		hud.say("Hold your fire! That's a merchant ship.", Hud.BAD, 3.0)


func _on_sail_ripped(target: Ship, _where: Vector3) -> void:
	if target == ship:
		hud.say("They've torn your sails! You're slower now.", Hud.BAD, 3.0)
		_explain_mending()


## The first time your ship gets hurt.
func _explain_mending() -> void:
	if not _knows_mending and carpenter.is_needed():
		_knows_mending = true
		hud.explain("Press R to have your crew mend the ship. Wood patches the hull and cloth mends the sails,\nbut the cannons load at half speed while they're busy.", 12.0)


## The burning ship comes up out of the sea.
func _on_ship_rose(enemy: SkeletonShip) -> void:
	if state != State.PLAYING or dungeon.is_on or enemy.distance_to(player.global_position) > 420.0:
		return
	hud.say("The sea's boiling. Something's coming up!", Hud.BAD, 4.0)
	player.shake(0.5)


func _on_noticed(enemy: SkeletonShip) -> void:
	hud.say("%s has seen you!" % enemy.patrol.title if enemy.patrol.is_burning else "Skeletons! They've spotted you.", Hud.BAD, 3.0)
	if not _knows_cannons:
		_knows_cannons = true
		hud.explain("Look out over the left or right side and click to fire your cannons.\nThe ring turns gold when they can hit. Villages are safe water.", 14.0)


func _on_skeleton_ship_sunk(enemy: SkeletonShip) -> void:
	if state != State.PLAYING or dungeon.is_on or ship.distance_to(enemy.position) > 260.0:
		return
	if enemy.victim and enemy.victim.hull > 0.0 and ship in enemy.hit_by:
		var thanks := randi_range(30, 50)
		captain.gold += thanks
		_save()
		hud.say("\"Thank you, captain!\" The merchant pays you %d gold." % thanks, Hud.GOLD, 5.0)
	else:
		hud.say("She's going down, and something in the water is still glowing." if enemy.patrol.carries else "She's going down! Grab what floats.", Hud.GOLD, 4.0)
		_lookout_rest = 6.0 # give you time to read that
	for person in ship.people:
		person.pose = Person.Pose.CHEER
	await get_tree().create_timer(5.0, false).timeout
	for person in ship.people:
		person.pose = Person.Pose.STAND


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
	carpenter.stop()
	sounds.play("sinking")
	battle.clear()
	hud.hide()
	player.hide()
	pause_menu.allowed = false
	menu_camera.make_current()
	_orbit = ship.heading + 2.4
	await get_tree().create_timer(SINKING_SECONDS).timeout
	var lost := captain.hold_used() > 0
	captain.cargo.clear()
	_save()
	open_spawn_menu("Your ship went down%s. The shipwrights have patched her up." % (", and your cargo with it" if lost else ""))


## Slowly moves the outside camera around the ship.
func _circle_ship(delta: float) -> void:
	_orbit += delta * 0.05
	var away := ship.type.length * 1.5 + 14.0
	var target := Vector3(ship.position.x, ship.type.mast_height * 0.4, ship.position.z)
	menu_camera.position = target + Vector3(sin(_orbit) * away, ship.type.length * 0.22, cos(_orbit) * away)
	menu_camera.look_at(target)
	# Leave room for the menu on the left.
	menu_camera.h_offset = -away * 0.24 if state != State.SINKING else 0.0


# --- Pressing E -----------------------------------------------------------------------

func _update_action(delta: float) -> void:
	var before := _spot
	_action = Callable()
	_spot = null
	var text := ""
	if not player.frozen:
		match player.mode:
			Player.Mode.WHEEL: text = _wheel_action()
			Player.Mode.DECK: text = _deck_action()
			Player.Mode.FOOT: text = _foot_action()

	if is_instance_valid(before) and before != _spot and _held > 0.0:
		before.held.emit(0.0) # you walked away
	if _spot and _spot.hold > 0.0:
		var spot := _spot
		# With a shovel in your hands, clicking digs as well.
		var pressed := Input.is_action_pressed("use") or spot.shovel and fighter.is_holding(Outfit.Item.SHOVEL) and Input.is_action_pressed("fire")
		_held = _held + delta if pressed and before == spot else 0.0
		spot.held.emit(minf(_held / spot.hold, 1.0))
		player.digging = spot.shovel and _held > 0.0
		hud.offer(text, _held / spot.hold)
		if _held >= spot.hold:
			_held = 0.0
			player.digging = false
			spot.used.emit()
		return
	_held = 0.0
	player.digging = false
	hud.offer(text)
	if _action.is_valid() and Input.is_action_just_pressed("use") and Engine.get_process_frames() > _page_closed + 1:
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
				_action = func() -> void: player.go_ashore(village.nearest_deck(player.position), player.yaw)
				return "Climb onto the pier"
	_spot = _nearest_spot()
	if _spot == null:
		return ""
	_action = _spot.used.emit
	if _spot in _beds:
		return "Rest until nightfall" if _is_early() else "Rest until morning"
	return _spot.prompt


## The closest thing you can use, favouring whatever you're looking at.
func _nearest_spot() -> Spot:
	var best: Spot = null
	var best_score := INF
	var look := player.look_direction()
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		var to := spot.global_position - player.global_position
		if not spot.enabled or to.length() > spot.reach or not spot.is_visible_in_tree():
			continue
		var facing := (look * Vector3(1, 0, 1)).normalized().dot((to * Vector3(1, 0, 1)).normalized())
		var score := to.length() - 2.0 * facing - spot.pull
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

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and state == State.PLAYING and not player.frozen:
		pause_menu.allowed = false
		sounds.play("paper")
		if dungeon.is_on:
			dungeon_map.open(dungeon, player.global_position, _bearing())
		else:
			map_screen.open(world, captain, player.global_position, _bearing(), ship.position, player.is_aboard(), _how_long_until_night())


func _open_market(village: Village) -> void:
	_stop_for_a_shop()
	market.open(captain, village)


func _open_map_shop() -> void:
	_stop_for_a_shop()
	map_shop.open(captain, world)


func _open_armory() -> void:
	_stop_for_a_shop()
	armory.open(captain, fighter.everything)


func _open_shipyard(village: Village) -> void:
	if moored_at != village:
		hud.say("\"Bring your ship to our pier and I'll see to her.\"", Hud.PLAIN, 4.0)
		return
	_stop_for_a_shop()
	menu_camera.make_current()
	_orbit = village.berth_heading() + 0.7
	shipyard.open(captain)


func _stop_for_a_shop() -> void:
	player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide()
	pause_menu.allowed = false


func _resume_playing() -> void:
	player.frozen = false
	player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show()
	pause_menu.allowed = true


func _update_hud() -> void:
	hud.show_ship(ship, player.is_aboard())
	hud.show_mending(carpenter)
	hud.show_wind(weather.wind, ship, weather.tailwind(ship))
	hud.show_captain(captain)
	hud.show_enemy(skeletons.hunter(ship) if player.is_aboard() else null)
	hud.show_health(fighter.health, not player.is_aboard() and (fighter.health < Fighter.FULL_HEALTH or ambush.is_on()))
	var marks := discoveries.compass_marks()
	for village in villages():
		marks.append({"at": village.harbor(), "kind": Compass.Kind.VILLAGE, "label": village.island.display_name})
	for other: MerchantShip in merchants.ships():
		if other.hunter and other.distance_to(player.global_position) < 450.0:
			marks.append({"at": other.position, "kind": Compass.Kind.SHIP, "label": "Merchant in trouble"})
	for enemy: SkeletonShip in skeletons.ships():
		if enemy.distance_to(player.global_position) < (SEEN_BURNING if enemy.patrol.is_burning else 450.0 if enemy.mood == SkeletonShip.Mood.HUNT else 300.0):
			marks.append({"at": enemy.position, "kind": Compass.Kind.SKELETON, "label": enemy.patrol.title if enemy.patrol.is_burning else "Skeletons"})
	if player.is_aboard() and not moored_at:
		for item in flotsam.loot:
			if World.flat_distance(item.position, ship.position) < Flotsam.SIGHT:
				marks.append({"at": item.position, "kind": Compass.Kind.LOOT, "label": "Something floating"})
	if not player.is_aboard():
		marks.append({"at": ship.position, "kind": Compass.Kind.SHIP, "label": "Your ship"})
	for guardian in ambush.standing():
		marks.append({"at": guardian.position, "kind": Compass.Kind.SKELETON, "label": ""})
	hud.compass.point(player.global_position, _bearing(), marks)


## Which way you're looking, in degrees clockwise from north.
func _bearing() -> float:
	var look := player.look_direction()
	return rad_to_deg(atan2(look.x, -look.z))


func _on_loot_taken(loot: Loot) -> void:
	if loot.supply:
		hud.say("+%s" % loot.supply.count(captain.stock(loot.supply, loot.supply_count)), Hud.GOOD)
	if loot.gold_max > 0:
		var found := randi_range(loot.gold_min, loot.gold_max)
		captain.gold += found
		hud.say("+%d gold" % found, Hud.GOLD)
	if loot.good:
		captain.stow(loot.good)
		hud.say("+1 %s" % loot.good.display_name, Hud.GOOD)
	if loot.has_scroll:
		discoveries.open_bottle()
	if loot.opens:
		captain.take_scroll_to(loot.opens)
		sounds.play("power")
		hud.say("%s! Press M to read it." % loot.opens.scroll_title, Hud.GOLD, 6.0)
		hud.explain("It opens the iron door on %s. Bring your best weapons.\nWhat you find in there is only yours once you've carried it out." % loot.opens.island, 14.0)
	_save()
