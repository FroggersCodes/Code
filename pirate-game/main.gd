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
const CURTAIN := 0.35 # seconds to fade out
const HELP_COMES := 45.0 # seconds you can lie there and wait for a friend
const HELP_FROM := 80.0 # metres
const HELPED_HEALTH := 40.0
const GIVE_UP := 1.2 # seconds you have to hold E
const SAVE := "user://captain.tres"
const SMITH_LINES: Array[String] = ["Not bad. For a pirate.", "I've seen worse. I've made worse.", "That hammer does half the work, you know.", "Mind where you point that."]
const FIRST_WINDOW := 28460 # each window of the game holds on to a number of its own, from here up
const WINDOWS := 8
const STAND_TO := 210.0 # how close skeletons have to be for the crew to go to the cannons
const GUN_REACH := 1.05 # how close to the back of a cannon you have to be to take it

@export var first_ship: ShipType
## What a new captain can hold.
@export var first_gear: Array[Gear] = []
## Where your progress is kept.
@export var save_file := SAVE
## Hull lost when you hit a rock or a ship, for every metre per second you were going.
@export var rock_damage := 2.2

var state := State.CHOOSING
var captain: Captain
## The village your ship's tied up at, or null.
var moored_at: Village:
	get:
		return ship.moored_at
	set(value):
		ship.moored_at = value

var _orbit := 0.6
var _rock_cooldown := 0.0
var _hint_cooldown := 0.0
var _knows_cannons := false
var _knows_guns := false
var cutscene := Cutscene.new()
var opening := Opening.new()
var doorman := Doorman.new()
var _knows_swords := false
var _knows_the_plank := false
var _knows_mending := false
var _knows_shelves := false
var _page_to_read := -1 # of the log, as soon as you've got a moment
var _has_woken_one := false # one of the totem's faces, on this trip
var _read_in := 0.0 # seconds
var _lookout_rest := 8.0 # seconds until your crew calls out again
var _action := Callable() # what pressing E does right now
var _sail_input := 0.0 # what your crew's doing with the sails
var _gold_before := 0
var _spot: Spot # the thing on land it does it to
var _held := 0.0 # seconds you've held E
var _beds: Array[Spot] = []
var _page_closed := -1 # the frame you put away something you were reading
var _circled: Ship # what the outside camera goes around
var _since_hit := 0.0 # seconds since you last felt something hit the ship
var _is_lost := false # your ship's going down, and you're not on it
var _waiting := 0.0 # seconds left for a friend to help you up
var _knows_wrecks := false
var _is_coming_out := false # you're on your way out of the mountain
var _trip_news := 0 # the last trip you've been told you can join
var _is_near_friends := false # the village on the start screen is
var _window := PacketPeerUDP.new() # holds this window's number

@onready var weather: Weather = $Weather
@onready var ocean: Ocean = $Ocean
@onready var world: World = $World
@onready var grass: Grass = $Grass
@onready var graphics: Graphics = $Graphics
@onready var ship: Ship = $Ship
@onready var gangplank: Gangplank = $Gangplank
@onready var murk: Murk = $Murk
@onready var flotsam: Flotsam = $Flotsam
@onready var drowned: DrownedShips = $DrownedShips
@onready var discoveries: Discoveries = $Discoveries
@onready var battle: Battle = $Battle
@onready var gunner: Gunner = $Gunner
@onready var carpenter: Carpenter = $Carpenter
@onready var fighter: Fighter = $Fighter
@onready var porter: Porter = $Porter
@onready var anvil: Anvil = $Anvil
@onready var quests: Quests = $Quests
@onready var ambush: Ambush = $Ambush
@onready var dungeon: Dungeon = $Dungeon
@onready var skeletons: SkeletonFleet = $SkeletonFleet
@onready var merchants: Merchants = $Merchants
@onready var folk: Folk = $Folk
@onready var wildlife: Wildlife = $Wildlife
@onready var sounds: Sounds = $Sounds
@onready var player: Player = $Player
@onready var party: Party = $Party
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
@onready var friends_menu: FriendsMenu = $UI/FriendsMenu
@onready var map_screen: MapScreen = $UI/MapScreen
@onready var dungeon_map: DungeonMap = $UI/DungeonMap
@onready var trip_report: TripReport = $UI/TripReport
@onready var ledger: Ledger = $UI/Ledger
@onready var journal: Journal = $UI/Journal
@onready var pages: Array[PaperScreen] = [map_screen, dungeon_map, trip_report, ledger, journal]
@onready var curtain: ColorRect = $UI/Curtain


func _ready() -> void:
	var window := _count_windows() if save_file == SAVE else 0
	if window > 0:
		save_file = SAVE.replace(".tres", "_%d.tres" % (window + 1))
	captain = Captain.load_or_start(save_file, first_ship, first_gear)
	world.check_scrolls(captain.scrolls)
	ocean.surround(world)
	flotsam.set_up(world)
	drowned.set_up(world)
	player.set_up(ship, ocean)
	player.look = captain.look
	gunner.set_up(captain, battle)
	carpenter.set_up(ship, captain)
	ship.breaches.nailed.connect(_nail)
	ship.breaches.sewn.connect(_sew)
	fighter.set_up(player, captain, hud)
	item_wheel.set_up(fighter.everything, captain)
	anvil.set_up(player)
	porter.set_up(party, player, fighter, captain, hud, ocean)
	porter.is_safe = _is_solid_ground
	discoveries.porter = porter
	ambush.set_up(player, fighter, hud)
	ambush.set_up_on(world)
	dungeon.set_up(weather, player, fighter, hud)
	discoveries.set_up(world, player, hud, captain)
	skeletons.is_needed = func(delve: Delve) -> bool: return captain.scroll_to(delve) == null
	skeletons.is_wanted = func(delve: Delve) -> bool: return skeletons.is_needed.call(delve) or party.lacks_scroll(delve)
	skeletons.set_up(world, weather)
	merchants.set_up(world, weather)
	folk.set_up(world)
	wildlife.set_up(world)
	party.set_up(player, ship, fighter, captain, [preload("res://ship/sloop.tres"), preload("res://ship/brig.tres"), preload("res://ship/galleon.tres")])
	party.sea.set_up(party, skeletons, merchants, battle, flotsam, weather, ocean, drowned)
	party.digs.set_up(party, discoveries, world, captain)
	party.fights.set_up(party, party.digs, ambush, dungeon, world, player, fighter, hud)
	party.loads.set_up(party, porter, captain)
	party.trip.set_up(party, dungeon)
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		party.delves.append(gate.delve)
	_circled = ship
	_refit()
	_connect_sounds()
	_connect_story()
	_connect_friends()
	for village in villages():
		_add_shop(village, village.trader_spot, "Talk to the trader", _open_market.bind(village))
		_add_shop(village, village.map_spot, "Talk to the map seller", _open_map_shop)
		_add_shop(village, village.smith_spot, "Talk to the smith", _open_armory)
		_add_shop(village, village.shipwright_spot, "Talk to the shipwright", _open_shipyard.bind(village))
		_beds.append(Spot.make("Rest", village.doors[0] + Vector3.UP, _rest, 2.4))
		village.add_child(_beds[-1])
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		gate.knocked.connect(_knock.bind(gate))
		gate.entered.connect(enter_dungeon)
	for yard: BoneYard in get_tree().get_nodes_in_group("bone_yards"):
		yard.ledger_read.connect(_read_ledger)

	item_wheel.picked.connect(fighter.take)
	item_wheel.swapped.connect(fighter.swap)
	flotsam.taken.connect(_on_loot_taken)
	drowned.rose.connect(_on_wreck_rose)
	drowned.groaned.connect(_on_wreck_groaned)
	party.sea.wreck_emptied.connect(_on_wreck_emptied)
	flotsam.no_room.connect(func(loot: Loot) -> void:
		_hint("You've no room for more %s." % loot.supply.many if loot.supply else "Your hold is full. Sell your cargo in a village." if loot.good else "Your shelves are full. Sell some treasure in a village."))
	porter.changed.connect(_save)
	porter.stowed.connect(_on_stowed)
	discoveries.changed.connect(_save)
	discoveries.disturbed.connect(ambush.begin)
	discoveries.forgotten.connect(func(treasure: Treasure) -> void:
		if ambush.treasure == treasure:
			ambush.stop())
	ambush.began.connect(_on_ambush)
	party.fights.began.connect(_on_ambush)
	fighter.fell.connect(_black_out)
	dungeon.leaving.connect(_leave_dungeon)
	dungeon.porter = porter
	dungeon.paid.connect(func(gold: int) -> void: captain.gold += gold)
	dungeon.unearthed.connect(func(prize: Prize, where: Transform3D, seconds: float) -> void:
		porter.leave(prize, where, false, false, seconds))
	dungeon.sent_up.connect(_send_up)
	dungeon.slipped_in.connect(func(room: Room, where: Vector3, facing: float) -> void:
		_behind_curtain(func() -> void:
			if dungeon.is_on:
				player.go_ashore(where, facing)
				dungeon.go_to(room)))
	battle.hit.connect(_on_ship_hit)
	battle.ripped.connect(_on_sail_ripped)
	gunner.ran_low.connect(func(left: int) -> void:
		hud.say("Only %s left." % Captain.CANNONBALLS.count(left) if left > 0 else "That was the last cannonball.", Hud.BAD, 3.0))
	gunner.ran_out.connect(func() -> void:
		hud.say("You're out of cannonballs. Traders sell them, and some islands have old guns.", Hud.BAD, 4.0))
	gunner.unmanned.connect(_on_unmanned)
	carpenter.finished.connect(func(report: String) -> void:
		party.orders.say(report)
		if is_on(ship):
			hud.say(report, Hud.PLAIN, 3.0))
	fighter.chopped.connect(discoveries.chop)
	weather.storm_coming.connect(func() -> void: if not dungeon.is_on: hud.say("Dark clouds are rolling in. There's a storm coming.", Hud.PLAIN, 4.0))
	skeletons.noticed_you.connect(_on_noticed)
	skeletons.sunk.connect(_on_skeleton_ship_sunk)
	skeletons.rose.connect(_on_ship_rose)
	skeletons.went_under.connect(func(enemy: SkeletonShip) -> void:
		if state == State.PLAYING and not dungeon.is_on and enemy.distance_to(player.global_position) < 400.0:
			hud.say("The sun's coming up. %s goes back under the sea." % enemy.patrol.title, Hud.PLAIN, 4.0))
	merchants.called_for_help.connect(func(other: MerchantShip) -> void:
		if state == State.PLAYING and player.is_aboard() and player.ship.moored_at == null and player.ship.distance_to(other.position) < 330.0:
			hud.say("A merchant is under attack! Help them and they'll pay you.", Hud.GOLD, 4.5))
	merchants.hailed.connect(func(_ship: MerchantShip) -> void:
		_hint(["\"Ahoy there!\"", "\"Fair winds, captain!\"", "\"Mind the skeletons!\""].pick_random()))
	spawn_menu.spawned.connect(spawn_at)
	shipyard.ship_changed.connect(_refit)
	map_shop.changed.connect(discoveries.refresh)
	armory.chosen.connect(_forge)
	anvil.finished.connect(_on_forged)
	for shop in shops:
		shop.changed.connect(_save)
		shop.closed.connect(_resume_playing)
	for page in pages:
		page.closed.connect(func() -> void:
			pause_menu.allowed = true
			_page_closed = Engine.get_process_frames())
	pause_menu.respawn_pressed.connect(open_spawn_menu)
	graphics.struggling.connect(func() -> void:
		hud.say("The game's running slowly. Press Esc to turn the graphics down.", Hud.PLAIN, 8.0))
	open_spawn_menu("The game's already open on this computer, so this window has a captain of its own." if window > 0 else "")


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
	player.hands.struck.connect(func() -> void:
		if player.nailing:
			sounds.play("hammer", 0.8, randf_range(0.94, 1.08)))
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
	porter.lifted.connect(func(_burden: Burden) -> void: sounds.play("pickup", 0.8, 0.8))
	porter.set_down.connect(func(burden: Burden) -> void: sounds.play_at("splash" if burden.is_afloat else "thud", burden.global_position, 0.7, 0.8))
	porter.stowed.connect(func(prize: Prize) -> void: sounds.play("pickup" if prize.is_small() else "chop", 0.8, 1.0 if prize.is_small() else 0.6))
	player.splashed.connect(_on_splash)
	player.dug.connect(func() -> void: sounds.play("dig"))
	player.footstep.connect(_on_footstep)
	player.bounced.connect(func() -> void: Burst.bubbles(dungeon, dungeon.to_local(player.global_position + Vector3.UP * 0.2), Vector3.UP, 0.35, 8))
	item_wheel.moved.connect(func() -> void: sounds.play("click", 0.5, 1.4))
	fighter.changed.connect(func() -> void: sounds.play("equip"))
	fighter.swung.connect(func() -> void: sounds.play("swing", 1.0, 0.7 / fighter.gear.seconds))
	fighter.shot.connect(func(gun: Gear) -> void:
		if gun.item == Outfit.Item.HARPOON_GUN:
			sounds.play("thud", 1.2, 1.5)
			sounds.play("swing", 1.2, 1.7)
			return
		sounds.play("blast" if gun.balls > 1 else "pistol", 1.0, clampf(1.25 - gun.damage * 0.0055, 0.7, 1.0) if gun.balls == 1 else 1.0)
		if gun.jumps > 0:
			sounds.play("clash", 0.8, 1.9))
	anvil.struck.connect(func(where: Vector3) -> void: sounds.play_at("clang", where, 0.8, randf_range(1.35, 1.5)))
	anvil.quenched.connect(func(_where: Vector3) -> void: sounds.play("sizzle", 1.4))
	fighter.thudded.connect(func(where: Vector3) -> void: sounds.play_at("thud", where))
	fighter.chopped.connect(func(where: Vector3) -> void: sounds.play_at("chop", where))
	fighter.cracked.connect(func(where: Vector3) -> void: sounds.play_at("crack", where))
	fighter.parried.connect(func(where: Vector3) -> void: sounds.play_at("clash", where))
	fighter.hurt.connect(func() -> void: sounds.play("hurt"))
	ambush.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	party.fights.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	dungeon.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	dungeon.dug_out.connect(sounds.add_room)
	fighter.warded.connect(func() -> void: sounds.play("chime", 0.7, 1.6))
	fighter.saved.connect(func() -> void:
		sounds.play("power")
		hud.say(dungeon.delve.saved, Hud.GOLD, 4.0))
	for local: Local in folk.everyone():
		if local.person.kind in [Person.Kind.SHIPWRIGHT, Person.Kind.SMITH]:
			var title := "hammer" if local.person.kind == Person.Kind.SHIPWRIGHT else "anvil"
			local.person.struck.connect(func() -> void: sounds.play_at(title, local.global_position + Vector3.UP))


func _on_footstep() -> void:
	var feet := player.global_position
	if dungeon.is_on:
		if dungeon.is_sea():
			sounds.play("step_wood" if dungeon.is_on_wood(feet) else "step_sand", 1.1, 0.72)
		else:
			sounds.play("step_wood" if dungeon.is_on_wood(feet) else "step_stone")
		return
	if player.mode == Player.Mode.CLIMB:
		sounds.play("step_wood", 0.8, 1.3)
		return
	var on_pier := villages().any(func(village: Village) -> bool: return village.is_on_pier(feet, 0.0))
	if player.is_aboard() or on_pier:
		sounds.play("step_wood")
	else:
		sounds.play("step_water" if ocean.height_at(feet) > feet.y + 0.1 else "step_sand")


## The gates in a ship's rail are open when there's a gangplank there or somebody's on the ladder.
func _open_gates(delta: float) -> void:
	var used: Array[Ladder] = [player.ladder if player.mode == Player.Mode.CLIMB else null]
	for mate in party.mates:
		if mate.doing == Mate.Doing.CLIMBING:
			used.append(Ladder.under(mate.global_position, self))
	for vessel in player.vessels:
		var ladders := vessel.model.ladders
		vessel.model.open_up(vessel.plank_side < 0.0 or ladders[0] in used, vessel.plank_side > 0.0 or ladders[1] in used, delta)


## You've hit the water. From high up you make a proper hole in it.
func _on_splash(speed: float) -> void:
	var hard := clampf(speed / 9.0, 0.25, 1.1)
	sounds.play("splash", lerpf(0.5, 1.1, hard), lerpf(1.25, 0.85, hard))
	if dungeon.is_on:
		return
	var feet := player.global_position
	Burst.splash(self, Vector3(feet.x, ocean.height_at(feet), feet.z), 0.5 * hard)
	if hard > 0.6:
		var ahead := (player.look_direction() * Vector3(1, 0, 1)).normalized()
		for side: float in [-0.5, 0.0, 0.5]: # they come up past your face
			Burst.bubbles(self, feet + Vector3.UP * 0.3 + ahead.rotated(Vector3.UP, side) * 1.5, Vector3.UP, 0.7, 30, 0.22)


func villages() -> Array[Village]:
	var list: Array[Village] = []
	list.assign(get_tree().get_nodes_in_group("villages"))
	return list


## How many times the game's already open on this computer. Every window needs a captain of its own,
## or they'd write over each other's.
func _count_windows() -> int:
	for i in WINDOWS:
		if _window.bind(FIRST_WINDOW + i, "127.0.0.1") == OK:
			return i
	return 0


func _save() -> void:
	ship.treasure = captain.shelves
	ship.totems = captain.totems
	party.loads.tell_shelves()
	captain.left_behind = porter.belongings()
	captain.save(save_file)


## Makes your ship match what you've bought.
func _refit() -> void:
	ship.hull_level = captain.upgrades.hull
	ship.sail_level = captain.upgrades.sails
	ship.mates = captain.aboard()
	ship.is_looking_for_home = not Doorman.is_home(captain)
	ship.gun_level = captain.upgrades.guns
	ship.refit(captain.ship, captain.paint, captain.cloth)
	ship.treasure = captain.shelves
	ship.totems = captain.totems
	if moored_at:
		ship.moor(moored_at, ship.berth)
	party.introduce() # friends need to see it too


## True if you're standing on a ship, or at its wheel.
func is_on(vessel: Ship) -> bool:
	return state == State.PLAYING and player.is_aboard() and player.ship == vessel


## Everyone who's on a ship, even if it's only friends.
func _is_manned(vessel: Ship) -> bool:
	return is_on(vessel) or not party.aboard(vessel).is_empty()


## Your ship, and the ones your friends have.
func captains_ships() -> Array[Ship]:
	var list: Array[Ship] = [ship]
	list.append_array(party.ships())
	return list


func _exit_tree() -> void:
	Person.stop_drawing()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1) # don't leap ahead after a stutter
	player.is_reading = pause_menu.visible or friends_menu.visible or pages.any(func(page: PaperScreen) -> bool: return page.visible)
	party.place = Mate.Place.AWAY if state != State.PLAYING else Mate.Place.DUNGEON if dungeon.is_on else Mate.Place.WORLD
	ocean.advance(delta)
	weather.update(get_viewport().get_camera_3d().global_position, state == State.PLAYING or Party.together, delta)
	if ship.hull <= 0.0:
		ship.sink(delta)
	elif state == State.PLAYING:
		_sail(delta)
	ship.float_on(ocean, delta)
	party.move_ships(ocean, delta)
	player.vessels = captains_ships()
	_open_gates(delta)

	# They only chase ships that somebody's on, and merchants while there's somebody to see it.
	var eyes := PackedVector3Array([get_viewport().get_camera_3d().global_position]) + party.eyes()
	var witnesses := PackedVector3Array([player.global_position]) + party.eyes()
	var targets := merchants.ships().filter(func(other: Ship) -> bool:
		for witness in witnesses:
			if other.distance_to(witness) < 450.0:
				return true
		return false)
	for vessel in captains_ships():
		if vessel.moored_at == null and vessel.hull > 0.0 and _is_manned(vessel) and not (vessel == ship and (opening.is_harmless() or cutscene.is_on)):
			targets.append(vessel)
	skeletons.update(targets, eyes, world, ocean, battle, flotsam, delta)
	merchants.update(player.ship if state == State.PLAYING else null, eyes, skeletons, battle, flotsam, world, ocean, delta)
	var ships := captains_ships()
	ships.append_array(skeletons.ships())
	ships.append_array(merchants.ships())
	for enemy in skeletons.ships():
		for merchant in merchants.ships():
			Ship.push_apart(enemy, merchant)
		for friend in party.ships():
			Ship.push_apart(enemy, friend)
	for merchant in merchants.ships():
		for friend in party.ships():
			Ship.push_apart(merchant, friend)
	for each in ships:
		each.model.set_wind(weather.wind)
	var at_sea: Array[Ship] = captains_ships().filter(func(vessel: Ship) -> bool: return vessel.moored_at == null and _is_manned(vessel))
	drowned.update(at_sea, ships, ocean, delta)
	for wreck in drowned.wrecks:
		for each in ships:
			if each != ship:
				wreck.ward_off(each)
	battle.update(ships, world, ocean, delta)
	if state == State.PLAYING and dungeon.is_on:
		_explore(delta)
	elif state == State.PLAYING:
		gangplank.lay(ship)
		player.update(delta)
		for vessel in captains_ships():
			_make_way(vessel, delta)
		_run_the_ship(delta)
		hud.visible = not cutscene.is_on
		fighter.is_safe = cutscene.is_on
		gunner.update(player, ship, skeletons.ships(), hud, delta)
		fighter.is_nursed = ship.has_knack(Shipmate.Knack.HERBS)
		fighter.update(_spot != null and _spot.shovel, delta)
		anvil.update(delta)
		ambush.update(delta)
		discoveries.update(delta)
		_mind_the_gates(delta)
		folk.update(player, delta)
		wildlife.update(player, player.ship, ocean, delta)
		_update_action(delta)
		opening.update(delta)
		doorman.update(delta)
		quests.update()
		quests.stones.let_you_touch(quests.step(Quests.Job.HERON) == "stones")
		_update_hud()
		graphics.watch()
		if player.is_aboard() and player.ship.hull <= 0.0 or ship.hull <= 0.0 and not Party.together:
			_go_down(player.ship if player.is_aboard() else ship)
	if Party.together:
		if state != State.PLAYING or dungeon.is_on:
			ambush.update(delta) # your friends could still be in the middle of it
		_share_the_pier()
		_share_the_wheel()
		if ship.hull <= 0.0 and state == State.PLAYING and not _is_lost:
			_lose_the_ship()
	if cutscene.is_on and (state != State.PLAYING or player.has_fallen):
		cutscene.stop()
	if state == State.PLAYING:
		_turn_to_the_page(delta)
	party.move_people(delta)
	porter.update(party.mates, delta)
	if state == State.CHOOSING and not _is_near_friends and _friend_to_follow():
		_offer_village(("%s isn't far from here." if party.state == Party.State.HOSTING else "You're in! %s isn't far from here.") % _friend_to_follow().called)
	if map_screen.visible:
		map_screen.move_to(player.global_position, _bearing(), ship.position, is_on(ship))
	if dungeon_map.visible and dungeon.is_on:
		dungeon_map.move_to(player.global_position, _bearing())
	var fight := party.fights.yours()
	weather.curse = move_toward(weather.curse, fight.threat.curse if fight else 0.0, delta * 0.4)
	item_wheel.allowed = state == State.PLAYING and not player.frozen
	if menu_camera.current:
		_circle_ship(delta)
	var hunter := skeletons.hunter(player.ship)
	var hunted := state == State.PLAYING and player.is_aboard() and hunter != null and hunter.distance_to(player.ship.position) < 300.0
	sounds.is_hushed = cutscene.is_speaking()
	if dungeon.is_on:
		sounds.update_below(dungeon.busy != null, dungeon.is_sea(), delta)
	else:
		sounds.update(weather, player.ship, player, world, wildlife, state == State.PLAYING, hunted or fight != null, delta)
	if captain.gold > _gold_before:
		sounds.play("coins")
	_gold_before = captain.gold
	var eye := get_viewport().get_camera_3d().global_position
	ocean.follow(eye)
	ocean.show_ships(ships, eye)
	ocean.show_rocks(world.rocks, eye)
	murk.look_from(get_viewport().get_camera_3d(), ocean)
	grass.follow(eye, world.nearest_island(eye))


## Your crew carries on wherever you are.
func _run_the_ship(delta: float) -> void:
	if player.is_aboard() and not player.frozen and Input.is_action_just_pressed("repair"):
		if player.ship.mates.is_empty():
			hud.say("There's nobody to mend her but you. Hold E next to a hole in the deck." if player.ship.breached else "There's nobody to mend her but you. Sew up the sails at the foot of the mast." if player.ship.torn >= 1.0 else "There's nothing to mend.", Hud.PLAIN, 4.0)
		elif player.ship == ship:
			carpenter.ask()
		else:
			party.orders.mend(player.ship)
	carpenter.update(delta)
	gunner.load_guns(ship, delta)
	if captain.satchel and is_on(ship):
		var unpacked := captain.unpack()
		if unpacked > 0:
			hud.say("You put what's in your satchel on the shelves.", Hud.GOOD, 2.5)
			sounds.play("pickup")
			_save()
	if ship.moored_at == null and ship.hull > 0.0 and not dungeon.is_on and _is_manned(ship):
		var floating := porter.in_reach_of(ship)
		if floating:
			_haul_aboard(floating)


## Your crew pulls something out of the water that somebody had been carrying.
func _haul_aboard(burden: Burden) -> void:
	if captain.can_take(burden.prize.good):
		if not porter.yours:
			porter.reach_for(burden, true)
	elif is_on(ship):
		_hint("You've no room for the %s." % burden.prize.describe())


## Whether something heavy could lie there.
func _is_solid_ground(where: Vector3) -> bool:
	if dungeon.is_on:
		return dungeon.is_solid(where)
	for volcano: Volcano in get_tree().get_nodes_in_group("volcanoes"):
		if volcano.burnt_by(where) != Vector3.INF:
			return false
	return true


func _on_stowed(prize: Prize) -> void:
	if prize.is_small():
		hud.say("+%s in your satchel" % prize.describe(), Hud.GOOD)
	elif Totems.is_one(prize.good):
		_set_totem(prize.good)
	elif prize.good.kind == Good.Kind.CARGO:
		hud.say("+1 %s in your hold" % prize.good.display_name.to_lower(), Hud.GOOD)
	else:
		hud.say("The %s is on your shelves." % prize.describe(), Hud.GOLD)
		if not _knows_shelves:
			_knows_shelves = true
			hud.explain("Traders in every village buy what's on your shelves while your ship's tied up at their pier.\nA bigger ship has room for more.", 10.0)


## It's in its place on your railing, and for a moment the whole ship notices.
func _set_totem(totem: Good) -> void:
	ship.totems = captain.totems
	Burst.glitter(ship, ship.totem_rail.spot_of(totem) + Vector3.UP * 0.35, TotemMaker.color_of(totem.look), 1.6)
	sounds.play("power", 1.0, 0.6)
	sounds.play("rumble", 0.9, 0.8)
	sounds.play("bell", 0.8, 0.7)
	if is_on(ship):
		player.shake(0.45)
	hud.say(Tale.line("totem.set.%d" % mini(captain.totems.size(), 2), {"totem": totem.display_name, "left": Totems.PLACES - captain.totems.size()}), Hud.GOLD, 6.0)
	_save()
	_page_to_read = Quests.FIVE
	_read_in = 6.5


## The crew steps aside for whoever's on deck, and goes to the cannons when there are skeletons about.
func _make_way(vessel: Ship, delta: float) -> void:
	var feet := PackedVector3Array()
	var held: Array[Cannons.Gun] = []
	if is_on(vessel):
		feet.append(vessel.to_local(player.global_position))
		if player.gun:
			held.append(player.gun)
	for mate in party.aboard(vessel):
		feet.append(vessel.to_local(mate.global_position))
		if mate.gun():
			held.append(mate.gun())
	vessel.held = held
	vessel.stand_to(_which_stations(vessel), delta)
	vessel.make_way(feet, delta)


## Which side the crew should be ready on: wherever you're looking, or wherever the skeletons are. 0 means neither.
func _which_stations(vessel: Ship) -> float:
	var enemy := skeletons.hunter(vessel)
	if not enemy or vessel.moored_at or enemy.distance_to(vessel.position) > STAND_TO:
		return 0.0
	if is_on(vessel) and absf(absf(player.yaw) - 90.0) < Gunner.ARC:
		return -signf(player.yaw)
	var off := vessel.forward().cross(Vector3.UP).dot(enemy.position - vessel.position)
	return signf(off) if absf(off) > 14.0 or vessel.stations == 0.0 else vessel.stations


# --- Spawning -------------------------------------------------------------------------

func open_spawn_menu(news := "") -> void:
	state = State.CHOOSING
	if dungeon.is_on:
		_come_out()
	_put_away_pages()
	hud.hide()
	for shop in shops:
		shop.hide()
	pause_menu.allowed = false
	player.hide()
	porter.put_down()
	player.ship = ship
	_waiting = 0.0
	anvil.stop()
	if not Party.together: # it carries on without you if there's anybody left
		ambush.stop()
	fighter.recover()
	if not Party.together:
		flotsam.clear()
		drowned.clear()
	menu_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_offer_village(news)


## Anywhere but the last village you were at. If you've got friends here, it's the one closest to them.
func _offer_village(news := "") -> void:
	var village: Village = villages().filter(func(any: Village) -> bool: return any.island.display_name != captain.home).pick_random()
	if opening.village(): # Mags is still waiting for you
		village = opening.village()
	var friend := _friend_to_follow()
	_is_near_friends = friend != null
	if friend:
		village = _closest_village(friend.whereabouts())
	party.orders.say_mooring(village, _free_berth(village)) # in case somebody's still on it
	ship.moor(village, _free_berth(village))
	_circled = ship
	_orbit = village.berth_heading() + 0.7
	spawn_menu.open(village, news, party.mates)


## Somebody who was here before you, or who's already playing.
func _friend_to_follow() -> Mate:
	for mate in party.mates:
		if mate.is_known and (mate.seat < party.seat or mate.place != Mate.Place.AWAY):
			return mate
	return null


func _closest_village(to: Vector3) -> Village:
	var closest: Village = null
	for village in villages():
		if not closest or World.flat_distance(village.global_position, to) < World.flat_distance(closest.global_position, to):
			closest = village
	return closest


func spawn_at(village: Village) -> void:
	_start_playing()
	_tie_up(village)
	sounds.play("bell")
	_step_ashore(ship, village, ship.berth)
	hud.say(village.island.display_name, Hud.GOLD, 3.0)
	quests.start_near(village.island.position)
	opening.arrive(village)
	if opening.is_on():
		opening.greet()
		return
	if not captain.has_journal:
		_page_to_read = 0
		_read_in = 0.5
	hud.explain("WASD to walk, Shift to run, Space to jump, E to use things, M for your map, J for the captain's log.\nHold Q to choose your sword, torch or shovel. Left click swings it, right click blocks.\nYour ship's at the end of the gangplank. The map seller in the village knows where treasure is buried.", 16.0)


## Straight onto a friend's ship. Yours waits for you in its berth.
func spawn_with(mate: Mate) -> void:
	_start_playing()
	_tie_up(spawn_menu.village)
	opening.arrive(spawn_menu.village)
	player.board(_by_the_wheel(mate.ship), mate.ship)
	hud.say("You're aboard %s's ship." % mate.called, Hud.GOLD, 3.0)


func _start_playing() -> void:
	spawn_menu.hide()
	state = State.PLAYING
	player.show()
	player.frozen = false
	player.has_fallen = false
	player.camera.make_current()
	pause_menu.allowed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.begin()


## Puts your ship in a berth, where they patch it up.
func _tie_up(village: Village) -> void:
	captain.home = village.island.display_name
	ship.moor(village, _free_berth(village))
	carpenter.stop()
	captain.top_up()
	_save()


func _free_berth(village: Village) -> int:
	var taken := party.taken_berths(village)
	for berth in Village.BERTHS:
		if berth not in taken:
			return berth
	return 0


## Puts you on the pier next to a ship, when the game begins.
func _step_ashore(vessel: Ship, village: Village, berth: int) -> void:
	player.go_ashore(village.arrival(vessel.type, berth), rad_to_deg(village.island.global_rotation.y))


## Where you wake up on a ship.
func _by_the_wheel(vessel: Ship) -> Vector3:
	return vessel.model.eye + Vector3(0.0, 0.0, -1.5)


## Fades out, does something, and fades back in. `after` happens once you can see again.
func _behind_curtain(change: Callable, after := Callable()) -> void:
	player.frozen = true
	var tween := create_tween()
	tween.tween_property(curtain, "modulate:a", 1.0, CURTAIN)
	tween.tween_callback(change)
	tween.tween_interval(0.15)
	tween.tween_property(curtain, "modulate:a", 0.0, 0.45)
	tween.parallel().tween_callback(func() -> void: player.frozen = false)
	if after:
		tween.tween_callback(after)


## With friends about, things can happen to you while you're reading.
func _put_away_pages() -> void:
	for page in pages:
		if page.visible:
			page.close()
	if friends_menu.visible:
		friends_menu.close()
	if pause_menu.visible:
		pause_menu.resume()


# --- Friends --------------------------------------------------------------------------

func _connect_friends() -> void:
	party.joined.connect(_on_friend_joined)
	party.left.connect(_on_friend_left)
	party.got_in.connect(open_spawn_menu.bind("You're in!"))
	party.broken_up.connect(func(reason: String) -> void:
		if state == State.CHOOSING:
			_offer_village(reason)
		else:
			hud.say(reason, Hud.BAD, 6.0))
	party.heard.connect(func(news: String) -> void: hud.say(news, Hud.PLAIN, 4.0))
	spawn_menu.came_aboard.connect(spawn_with)
	spawn_menu.friends_pressed.connect(friends_menu.open.bind(spawn_menu))
	pause_menu.friends_pressed.connect(friends_menu.open.bind(pause_menu))
	friends_menu.set_up(party, captain)
	map_screen.party = party
	friends_menu.closed.connect(_save)
	friends_menu.you_changed.connect(party.introduce)
	party.helped_up.connect(_get_up)
	party.trip.opened.connect(_on_friends_trip)
	party.trip.called_off.connect(_on_trip_called_off)
	market.sold.connect(party.loads.share_out)
	party.loads.paid.connect(func(mate: Mate, gold: int, what: String) -> void:
		hud.say("%s sold %s, and you get %d gold for it too." % [mate.called, what, gold], Hud.GOLD, 5.0)
		_save())
	party.loads.handed_over.connect(func(mate: Mate, prize: Prize) -> void:
		if Totems.is_one(prize.good):
			_set_totem(prize.good)
			return
		hud.say("%s put the %s %s." % [mate.called, prize.describe(), "in your hold" if prize.good.kind == Good.Kind.CARGO else "on your shelves"], Hud.GOLD, 4.0)
		sounds.play_at("chop", ship.to_global(ship.model.hatch), 0.8, 0.6))
	party.loads.moved.connect(func(burden: Burden) -> void:
		sounds.play_at("splash" if burden.is_afloat else "thud", burden.global_position, 0.7, 0.8))
	gunner.asked.connect(party.orders.fire)
	gunner.asked_for_one.connect(party.orders.fire_one)
	party.orders.told_to_fire_one.connect(func(gun: Cannons.Gun, velocity: Vector3) -> void: gunner.fire_one(ship, gun, velocity))
	party.orders.has_nailed.connect(_nail)
	party.orders.has_sewn.connect(_sew)
	party.orders.heard.connect(func(text: String) -> void: hud.say(text, Hud.PLAIN, 3.0))
	party.orders.told_to_mend.connect(carpenter.ask)
	party.orders.told_to_fire.connect(func(side: float, target: Ship, spot: Vector3) -> void: gunner.fire(ship, side, target, spot))
	party.orders.told_to_moor.connect(func(village: Village) -> void:
		if not moored_at and ship.hull > 0.0 and World.flat_distance(village.harbor(), ship.position) < MOORING_RANGE * 1.4:
			_moor(village))
	party.orders.is_mooring.connect(func(vessel: Ship, village: Village, berth: int) -> void:
		if is_on(vessel):
			_behind_curtain(func() -> void:
				if is_on(vessel):
					if player.mode == Player.Mode.WHEEL:
						player.leave_wheel()
					sounds.play("bell")
					_say_youre_in(village, berth)))


# --- The story ------------------------------------------------------------------------

func _connect_story() -> void:
	quests.stones = get_tree().get_first_node_in_group("stones")
	quests.give_map = func() -> void:
		discoveries.give_bells_map()
		sounds.play("paper")
		hud.say("Captain Bell's map! Press M to read it.", Hud.GOLD, 4.0)
		_save()
	quests.has_box = func() -> bool: return captain.shelves.any(_is_strongbox) or porter.belongings().any(_is_strongbox)
	quests.hand_over_box = func() -> bool:
		if not porter.yours or not _is_strongbox(porter.yours.prize):
			return false
		porter.let_go()
		return true
	opening.set_up(captain, ship, player, quests, folk, discoveries, hud, sounds, world, battle, ocean, villages())
	opening.is_fighting = func() -> bool: return party.fights.yours() != null
	opening.is_reading = func() -> bool: return _page_to_read >= 0
	opening.play_on_deck = func(title: String, names: Dictionary, then: Callable) -> void: _play_aboard(title, names, then)
	doorman.set_up(captain, ship, player, quests, hud, sounds, drowned)
	doorman.play = func(title: String, then: Callable, guest: Person) -> void: _play_aboard(title, {}, then, guest)
	doorman.dock = _take_on
	doorman.is_quiet = _is_quiet
	doorman.found.connect(party.sea.raise_wreck)
	doorman.went_home.connect(func() -> void:
		_refit()
		hud.explain(Tale.page("knack.tull.home"), 12.0)
		_save())
	opening.gave_log.connect(func() -> void:
		if not captain.has_journal:
			_page_to_read = 0
			_read_in = 0.3)
	add_child(opening)
	add_child(doorman)
	quests.opening = opening
	quests.ship_at = func() -> Vector3: return ship.position
	quests.takes_on.connect(_take_on)
	market.sold.connect(func(_prize: Prize, _price: int) -> void: opening.earned())
	folk.guide_came.connect(func() -> void: quests.listen_to(Opening.GUIDE))
	for id in captain.crew:
		folk.see_off(id)
	quests.scene.connect(func(who: Storyteller, lines: Array[Tale.Line], then: Callable) -> void: _play_scene(who, lines, then))
	for local in folk.everyone():
		local.talked.connect(func(lines: Array[Tale.Line]) -> void: _play_scene(local, lines))
	cutscene.world = world
	add_child(cutscene)
	quests.set_up(captain, folk, weather, sounds, hud)
	quests.widow_at = func() -> Vector3:
		for enemy: SkeletonShip in skeletons.ships():
			if enemy.patrol.part == Quests.WIDOW:
				return enemy.position
		return skeletons.get_node("TheGrinningWidow").position
	quests.moved_on.connect(_save)
	quests.found_page.connect(_on_page_found)
	quests.gave_map.connect(func() -> void:
		discoveries.give_scroll("\"Press M to read it.\"")
		_save())
	party.tale.set_up(party, quests)
	party.tale.friend_finished.connect(func(mate: Mate, job: int) -> void:
		var before := captain.pages.size()
		quests.friend_finished(job as Quests.Job)
		if captain.pages.size() > before:
			hud.say("%s has found a page of the log for both of you. Press J to read it." % mate.called, Hud.GOLD, 6.0)
			_save())
	party.tale.touched.connect(_hear_stone)
	skeletons.is_going_on = func(part: StringName) -> bool:
		return party.tale.is_anyone_in(SharedTale.Part.WIDOW) and not _is_box_about() if part == Quests.WIDOW else false
	skeletons.sunk.connect(func(enemy: SkeletonShip) -> void:
		if enemy.patrol.part == Quests.WIDOW and party.runs_the_sea():
			var box := Prize.make(Wares.STRONGBOX)
			porter.leave(box, Transform3D(Basis.IDENTITY, enemy.position * Vector3(1.0, 0.0, 1.0) + enemy.forward() * 6.0), true, true))
	quests.stones.touched.connect(func(stone: int) -> void:
		if weather.is_day():
			hud.say(Tale.line("stones.day"), Hud.PLAIN, 4.0)
			return
		party.tale.touch(stone)
		_hear_stone(stone))
	quests.stones.page_taken.connect(func() -> void:
		quests.stones.sleep()
		quests.find_page(5))
	dungeon.wants_page = func() -> bool: return not quests.has_page(_page_in_here())
	dungeon.page_taken.connect(func() -> void: quests.find_page(_page_in_here()))
	dungeon.wants_totem = func() -> bool: return dungeon.delve.totem not in captain.totems
	dungeon.who_is_beaten = func() -> int: return captain.beaten.get(dungeon.delve, 0)
	dungeon.is_unfinished = func() -> bool: return _has_woken_one and (not captain.still_to_beat(dungeon.delve).is_empty() or not _has_totem(dungeon.delve.totem))
	dungeon.boss_fell.connect(func(boss: int) -> void:
		if captain.beat(dungeon.delve, boss):
			_has_woken_one = true
			_save())
	quests.has_totem = _has_totem
	discoveries.found_bells_box.connect(quests.find_page.bind(3))
	journal.turned.connect(func() -> void: sounds.play("paper", 0.8, 1.15))
	journal.tracked.connect(func(job: int) -> void:
		quests.track(job)
		sounds.play("click", 0.6, 1.2)
		_save())
	journal.closed.connect(func() -> void: player.frozen = false)


static func _is_strongbox(prize: Prize) -> bool:
	return prize.good == Wares.STRONGBOX


## Somebody's got the strongbox, or it's lying about somewhere.
func _is_box_about() -> bool:
	return captain.shelves.any(_is_strongbox) or porter.burdens.any(func(burden: Burden) -> bool: return _is_strongbox(burden.prize)) \
			or party.mates.any(func(mate: Mate) -> bool: return mate.ship.treasure.any(_is_strongbox))


## You've got a totem, but it isn't on your ship yet. It could be on a beach somewhere.
func _has_totem(totem: Good) -> bool:
	return totem in captain.totems or porter.burdens.any(func(burden: Burden) -> bool:
		return burden.prize.good == totem and (burden == porter.yours or burden.carrier == Burden.NOBODY and burden.global_position.y < Porter.BELOW))


## The page of the log that's in the dungeon you're in.
func _page_in_here() -> int:
	return Quests.WITH_THE_KING if dungeon.delve == Quests.DROWNED else Quests.IN_THE_MOUNTAIN


## Somebody's put a hand on one of the stones.
func _hear_stone(stone: int, _by: Mate = null) -> void:
	var stones := quests.stones
	var before := stones.woken
	var was_right := stones.wake(stone)
	if player.is_aboard() or dungeon.is_on or player.global_position.distance_to(stones.global_position) > 60.0:
		return
	if not was_right:
		sounds.play("rumble", 0.6, 1.5)
		hud.say(Tale.line("stones.wrong"), Hud.BAD, 4.0)
	elif stones.woken > before:
		sounds.play("chime", 1.0, 0.55 + 0.1 * stones.woken)
		hud.say(Tale.line("stones.%d" % stones.woken), Hud.PLAIN, 6.0)
		player.shake(0.12)
		if stones.is_open():
			await get_tree().create_timer(6.0, false).timeout
			if stones.is_open() and state == State.PLAYING:
				sounds.play("rumble", 0.8)
				hud.say(Tale.line("stones.open"), Hud.GOLD, 4.0)


func _on_page_found(number: int, is_from_friend: bool) -> void:
	discoveries.refresh() # Captain Bell's map isn't any use now
	_save()
	if not is_from_friend:
		_page_to_read = number
		_read_in = 1.2 if dungeon.is_on or number == 3 else 0.3
		sounds.play("paper")


## Opens the log as soon as nothing else is going on.
func _turn_to_the_page(delta: float) -> void:
	if _page_to_read < 0 or player.frozen or not player.visible or player.has_fallen:
		return
	_read_in -= delta
	if _read_in > 0.0:
		return
	var page := _page_to_read
	_page_to_read = -1
	open_journal(page)


## Opens it where a page is, or at the list of quests.
func open_journal(page := 0) -> void:
	pause_menu.allowed = false
	player.frozen = true
	sounds.play("paper")
	if captain.has_journal:
		journal.open(captain, quests, page)
		return
	captain.has_journal = true
	_save()
	journal.introduce(captain, quests)


func _on_friend_joined(mate: Mate) -> void:
	get_tree().paused = false # nobody can stop the game any more
	Engine.time_scale = 1.0
	hud.say("%s has joined you." % mate.called, Hud.GOLD, 4.0)
	sounds.play("bell")
	mate.made_noise.connect(func(title: String, where: Vector3, pitch: float) -> void: sounds.play_at(title, where, 1.0, pitch))
	mate.ship.hammered.connect(func(where: Vector3) -> void: sounds.play_at("hammer", where))
	mate.ship.breaches.nailed.connect(func(place: int) -> void: party.orders.nail(mate.ship, place))
	mate.ship.breaches.sewn.connect(func() -> void: party.orders.sew(mate.ship))
	mate.guns_loaded.connect(func() -> void: if is_on(mate.ship): sounds.play("reload"))
	mate.bumped.connect(func() -> void: if _since_hit > 0.5: _feel_a_hit(0.4, mate.ship))


func _on_friend_left(mate: Mate) -> void:
	if state != State.CHOOSING:
		hud.say("%s has gone home." % mate.called, Hud.PLAIN, 4.0)
	if _circled == mate.ship:
		_circled = ship
	if player.ship == mate.ship:
		if state == State.PLAYING and player.is_aboard():
			open_spawn_menu("%s has gone home, and took their ship." % mate.called)
		player.ship = ship
	player.vessels.erase(mate.ship)
	if state == State.CHOOSING:
		spawn_menu.show_friends(party.mates)


## If two of you tie up in the same place at the same moment, whoever joined first can stay.
func _share_the_pier() -> void:
	if not moored_at:
		return
	for mate in party.mates:
		if mate.seat < party.seat and mate.ship.moored_at == moored_at and mate.ship.berth == ship.berth:
			ship.moor(moored_at, _free_berth(moored_at))


## If you both grab the wheel at the same moment, whoever joined first keeps it.
func _share_the_wheel() -> void:
	var other := party.helmsman(player.ship)
	if state == State.PLAYING and player.mode == Player.Mode.WHEEL and other and other.seat < party.seat:
		player.leave_wheel()
		_hint("%s has the wheel." % other.called)


## Your ship goes down while you're somewhere else, so your friends' game goes on and so does yours.
func _lose_the_ship() -> void:
	_is_lost = true
	carpenter.stop()
	hud.say("Your ship's going down!", Hud.BAD, 4.0)
	await get_tree().create_timer(SINKING_SECONDS).timeout
	_is_lost = false
	if ship.hull > 0.0:
		return # you've gone back to a village since then
	var village := _closest_village(ship.position)
	var news := _lose_everything()
	_tie_up(village)
	hud.say("They've patched up your ship at %s.%s" % [village.island.display_name, news], Hud.PLAIN, 8.0)


## Your cargo goes down with your ship, but treasure's in good strong chests, so that floats. Returns what to say
## about it.
func _lose_everything() -> String:
	var had_cargo := captain.hold_used() > 0
	var had_treasure := not captain.shelves.is_empty()
	captain.cargo.clear()
	porter.wash_off(ship)
	porter.spill(captain.shelves, ship.position)
	captain.shelves = []
	if had_treasure:
		return "%s Your treasure's still floating where she went down." % (" The cargo's gone." if had_cargo else "")
	return " The cargo's gone." if had_cargo else ""


# --- Fighting -------------------------------------------------------------------------

func _on_ambush(_threat: Threat) -> void:
	if not _knows_swords:
		_knows_swords = true
		hud.explain("Click to swing, and hold right click to block. Block just before they hit you\nand they'll lose their balance. If it's too much, run away and come back later.", 12.0)


## You're out of health, but a friend could still help you up.
func _black_out() -> void:
	_put_away_pages()
	porter.put_down()
	player.frozen = true
	player.has_fallen = true
	var friends := _who_could_help()
	if friends.is_empty():
		_wake_up()
		return
	_waiting = HELP_COMES
	_held = 0.0
	hud.say("You're down! %s can help you up." % (friends[0].called if friends.size() == 1 else "Your friends"), Hud.BAD, 6.0)


## Friends who aren't far away and are still on their feet. In the dungeon it's all of them, because there's
## only one way out of there for all of you.
func _who_could_help() -> Array[Mate]:
	return party.mates.filter(func(mate: Mate) -> bool:
		return mate.is_known and mate.place == party.place and mate.is_standing() and (dungeon.is_on or mate.global_position.distance_to(player.global_position) < HELP_FROM))


## Every frame while you're waiting for that. It can take a while to get to you in the dungeon.
func _lie_there(delta: float) -> void:
	if not dungeon.is_on:
		_waiting -= delta
	_held = _held + delta if Input.is_action_pressed("use") else 0.0
	hud.offer("Hold to give up", _held / GIVE_UP)
	var leader := party.trip.leader
	var is_being_carried_out := dungeon.is_on and leader and leader.place != Mate.Place.DUNGEON
	if _waiting <= 0.0 or _held >= GIVE_UP or _who_could_help().is_empty() and not is_being_carried_out:
		_waiting = 0.0
		_held = 0.0
		hud.offer("")
		_wake_up()


func _get_up(by: Mate) -> void:
	if _waiting <= 0.0:
		return
	_waiting = 0.0
	_held = 0.0
	player.has_fallen = false
	player.frozen = false
	fighter.get_up(HELPED_HEALTH)
	sounds.play("equip")
	hud.say("%s helped you up." % by.called, Hud.GOOD, 3.0)


## Nobody's coming. You wake up on your ship, with a bit less gold.
func _wake_up() -> void:
	_is_coming_out = dungeon.is_on
	_put_away_pages()
	pause_menu.allowed = false
	await get_tree().create_timer(1.6, false).timeout
	if state != State.PLAYING:
		return
	if dungeon.is_on:
		_behind_curtain(func() -> void:
			var lost := dungeon.haul.describe()
			var door := dungeon.delve.door
			var scroll := captain.scroll_to(dungeon.delve) if dungeon.is_led_by_you else null
			if scroll and dungeon.haul.gold > 0:
				scroll.times_robbed += 1
			player.has_fallen = false
			fighter.recover()
			_come_out()
			pause_menu.allowed = true
			hud.say("You wake up outside %s.%s" % [door, " You've lost %s." % lost.to_lower() if lost != "" else ""], Hud.BAD, 7.0))
		return
	_behind_curtain(func() -> void:
		var lost := mini(int(captain.gold * 0.1), MOST_ROBBED)
		captain.gold -= lost
		_gold_before = captain.gold
		_save()
		player.has_fallen = false
		player.board(_by_the_wheel(ship), ship)
		if not Party.together:
			ambush.stop()
		fighter.recover()
		pause_menu.allowed = true
		hud.say("You wake up on your ship.%s" % (" %d gold is missing." % lost if lost > 0 else ""), Hud.BAD, 5.0))


# --- Down below ---------------------------------------------------------------

## Knocking only works if you've got the right scroll on you.
func _knock(gate: WayIn) -> void:
	_hear_gate(gate, &"knock")
	var scroll := captain.scroll_to(gate.delve)
	if scroll:
		_roll_open(gate, scroll.number)
		party.trip.open(gate.delve, scroll.number)
		sounds.play("power", 0.8)
		player.shake(0.35)
		hud.say(gate.delve.opens % gate.delve.scroll_title, Hud.GOLD, 5.0)
		return
	captain.hear_of(gate.delve)
	_save()
	hud.explain(gate.delve.locked, 12.0)
	await get_tree().create_timer(1.3, false).timeout
	for i in 3: # something on the other side
		_hear_gate(gate, &"answer", 0.6)
		await get_tree().create_timer(0.45, false).timeout
	if state == State.PLAYING and not dungeon.is_on:
		hud.say(gate.delve.answer, Hud.PLAIN, 3.0)


## The door starts to roll, and by the time it's open the dungeon has to be there.
func _roll_open(gate: WayIn, number: int) -> void:
	dungeon.prepare(number, null, gate.delve)
	var scroll := captain.scroll_to(gate.delve)
	dungeon.left_over = party.trip.left_over if party.trip.leader else scroll.left_over() if scroll else 1.0
	gate.open()
	_hear_gate(gate, &"open")


func _hear_gate(gate: WayIn, what: StringName, pitch := 1.0) -> void:
	for title in gate.sounds_of(what):
		sounds.play_at(title, gate.global_position + Vector3.UP, 1.0, pitch)


## Digs while a door opens, and shuts it again if you walk away. If a friend has opened one, it's open for
## you as well.
func _mind_the_gates(delta: float) -> void:
	var trip := party.trip
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		var away := gate.global_position.distance_to(player.global_position)
		if trip.leader and trip.delve == gate.delve and dungeon.number != trip.number and away < LOST_INTEREST * 0.8:
			_roll_open(gate, trip.number)
			if _trip_news != trip.number:
				_trip_news = trip.number
				hud.say("%s has opened %s. You can follow them in." % [trip.leader.called, gate.delve.door], Hud.GOLD, 5.0)
		if not gate.is_open:
			continue
		dungeon.update(delta)
		if away > LOST_INTEREST:
			gate.close()
			dungeon.clear()
			trip.close()
		elif not player.frozen and not player.is_aboard():
			gate.check(player.global_position)


## Far away, so it'll take you a moment to get there.
func _on_friends_trip(mate: Mate) -> void:
	if state != State.PLAYING or dungeon.is_on:
		return
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate.delve == party.trip.delve and gate.global_position.distance_to(player.global_position) > LOST_INTEREST:
			hud.say("%s has opened %s on %s." % [mate.called, gate.delve.door, gate.delve.island], Hud.GOLD, 5.0)


## Whoever was leading has left, so there's no way in any more, and everyone who's in there comes out.
func _on_trip_called_off(reason: String) -> void:
	if dungeon.is_on:
		_leave_dungeon(reason)
		return
	porter.clear_dungeon()
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate.is_open:
			gate.close()
			dungeon.clear()
			_hear_gate(gate, &"shut")
			if state == State.PLAYING:
				hud.say(reason, Hud.PLAIN, 5.0)
				if gate.is_in_tunnel(player.global_position):
					_put_outside(gate)


func _read_ledger() -> void:
	pause_menu.allowed = false
	sounds.play("paper")
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate is ForgeGate:
			captain.hear_of(gate.delve)
	_save()
	ledger.open()


## Goes in. The dungeon has to have been prepared.
func enter_dungeon() -> void:
	var trip := party.trip
	var leader := trip.leader
	if leader and not trip.is_inside:
		_hint("%s has to go in first." % leader.called)
		return
	if not dungeon.is_dug(): # a slow computer needs a bit longer than the door
		_hint("The way in is still opening up.")
		return
	if leader and not trip.is_the_same():
		_hint("The tunnels look different from here, so you can't follow %s." % leader.called)
		return
	if not Party.together:
		ambush.stop()
	porter.put_down()
	_behind_curtain(func() -> void:
		if trip.leader != leader or not dungeon.plan:
			return # they've just come out again
		hud.hush()
		hud.show_fight(null)
		_show_world(false)
		_has_woken_one = false
		dungeon.enter(leader == null)
		trip.go_in()
		hud.show_trip(dungeon))


## One frame of being down there.
func _explore(delta: float) -> void:
	player.update(delta)
	_run_the_ship(delta)
	fighter.update(false, delta)
	dungeon.update(delta)
	_update_action(delta)
	_update_trip_hud()
	graphics.watch()


func _update_trip_hud() -> void:
	hud.show_ship(ship, false)
	hud.show_enemy(null)
	hud.show_health(fighter.health, true)
	hud.show_friends(party.mates)
	var marks := dungeon.compass_marks()
	hud.compass.point(player.global_position, _bearing(), marks)


## Everything outside. It carries on without you, but you can't see it from in there.
func _show_world(is_seen: bool) -> void:
	for each: Node3D in [world, ocean, grass, ship, gangplank, party.fleet, party.fights, flotsam, drowned, discoveries, battle, ambush, skeletons, merchants, folk, wildlife]:
		each.visible = is_seen


## The hoist takes what's in your arms up to the beach.
func _send_up() -> void:
	var good := porter.yours.prize.good
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate.delve == dungeon.delve:
			porter.send_to(gate.arrival(dungeon.haul.sent.size() + party.seat * 3))
	dungeon.haul.sent.append(good)
	dungeon.found.emit()
	hud.say(dungeon.delve.sent_up, Hud.GOLD, 4.0)


## Back out into the daylight, with whatever's in your sack. `reason` is why, if it wasn't your own idea.
func _leave_dungeon(reason := "") -> void:
	if _is_coming_out or player.frozen and reason == "":
		return # you're on your way already
	_is_coming_out = true
	_put_away_pages()
	_stand_up()
	var haul := dungeon.haul
	var delve := dungeon.delve
	var scroll := captain.scroll_to(delve)
	var is_unfinished: bool = scroll != null and dungeon.is_unfinished.call()
	if haul.is_empty() and not porter.yours:
		_behind_curtain(func() -> void:
			_come_out()
			hud.say(reason if reason != "" else "You leave with nothing%s." % (", but %s still glows" % _in_a_sentence(delve.scroll_title) if scroll else ""), Hud.PLAIN, 5.0))
		return
	for good in haul.goods:
		captain.pocket(Prize.make(good))
	for gear in haul.gear:
		if gear not in captain.gear:
			captain.gear.append(gear)
	captain.gather(haul.stuff)
	captain.trips += 1
	if haul.beaten != "" and delve.totem not in captain.totems:
		haul.totem_news = "%s|%d of %d faces awake" % [delve.totem.display_name, captain.count_beaten(delve), Totems.FACES]
	if scroll:
		if is_unfinished: # there's somebody down there you haven't met
			scroll.times_robbed = 0
		else:
			captain.dungeon_scrolls.erase(scroll)
		if delve not in captain.been_to:
			captain.been_to.append(delve)
	_behind_curtain(func() -> void:
		_come_out()
		if reason != "":
			hud.say(reason, Hud.PLAIN, 5.0)
		_save(), func() -> void:
		pause_menu.allowed = false
		sounds.play("treasure")
		trip_report.open(haul, delve.still_works % delve.scroll_title if is_unfinished else delve.used_up % delve.scroll_title if scroll else delve.win_one))


## "The Ember Scroll" is "the Ember Scroll" when it isn't at the start.
func _in_a_sentence(title: String) -> String:
	return title.replace("The ", "the ")


## If you were lying on the floor.
func _stand_up() -> void:
	_waiting = 0.0
	_held = 0.0
	player.has_fallen = false
	fighter.recover()


## Puts you down in front of the door. If you still have the scroll it was opened with, it leads somewhere
## else now.
func _come_out() -> void:
	var delve := dungeon.delve
	var scroll := captain.scroll_to(delve) if dungeon.is_led_by_you else null
	dungeon.leave()
	party.trip.come_out()
	if not party.trip.leader: # or you could still go back for it
		porter.clear_dungeon()
	_is_coming_out = false
	_show_world(true)
	if scroll:
		scroll.move_the_tunnels(captain.boss_for(delve))
		_save()
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		gate.close()
		if gate.delve == delve:
			_put_outside(gate)


func _put_outside(gate: WayIn) -> void:
	var step := gate.doorstep()
	player.go_ashore(step.origin, rad_to_deg(step.basis.get_euler().y) + 180.0)


# --- Resting --------------------------------------------------------------------------

## At the inn, until it gets dark or until it's light again.
func _rest() -> void:
	var is_early := _is_early()
	_behind_curtain(func() -> void:
		party.sea.sleep_until(DUSK if is_early else MORNING)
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
	_since_hit += delta
	_gather(delta)
	var helmsman := party.helmsman(ship)
	var helm := player.helm() if is_on(ship) and player.mode == Player.Mode.WHEEL else helmsman.helm if helmsman else Vector2.ZERO
	var sail_input := helm.y
	if moored_at:
		if sail_input <= 0.0:
			return
		moored_at = null
		if not helmsman:
			hud.explain("W lets the sails out, S rolls them up. A and D steer.\nE lets go of the wheel, and she holds her course.", 10.0)
		ship.anchored = false
	elif helmsman:
		ship.anchored = false

	if not _is_manned(ship):
		ship.anchored = true # man overboard! She stops and waits for you.
		sail_input = -1.0
	ship.wind_help = _edge_of_the_map() * (1.25 if discoveries.gift_of_wind > 0.0 else weather.push(ship))
	if sail_input != _sail_input and sail_input != 0.0 and ship.sails != (1.0 if sail_input > 0.0 else 0.0):
		sounds.play_at("sails", ship.to_global(Vector3(0.0, ship.type.mast_height * 0.4, 0.0)))
	_sail_input = sail_input
	ship.steer(sail_input, helm.x, delta)
	var speed := ship.speed
	if world.keep_afloat(ship) and speed > 2.0 and is_on(ship):
		_hint("You've run aground.")
	var impact := world.bounce_off_rocks(ship)
	if impact > 1.0 and _rock_cooldown <= 0.0: # gentle scrapes are free
		var damage := ceilf(impact * rock_damage)
		_crash(damage, impact, "You hit a rock! -%d hull" % int(damage), Hud.BAD)
	for wreck in drowned.wrecks:
		impact = wreck.ward_off(ship)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			_crash(ceilf(impact * rock_damage * 0.5), impact, "You hit the wreck!", Hud.BAD)
	for other in skeletons.ships():
		impact = Ship.push_apart(ship, other)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			other.hurt(impact * rock_damage, ship)
			_crash(ceilf(impact * rock_damage * 0.6), impact, "You rammed them!")
	for other in merchants.ships():
		impact = Ship.push_apart(ship, other)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			_crash(ceilf(impact * rock_damage * 0.6), impact, "\"Watch where you're going!\"")
	for other in party.ships():
		impact = Ship.push_apart(ship, other)
		if impact > 2.0 and _rock_cooldown <= 0.0:
			_crash(0.0, impact, "Friends don't ram friends!")


## Your ship has run into something.
func _crash(damage: float, impact: float, text: String, color := Hud.PLAIN) -> void:
	_rock_cooldown = 1.0
	damage_ship(damage, clampf(impact / 8.0, 0.2, 1.2))
	if is_on(ship):
		hud.say(text, color)


## Grabs whatever floats past the ship you're on.
func _gather(delta: float) -> void:
	var is_out := player.ship.moored_at == null
	if not is_out and not Party.together:
		return
	flotsam.update(player.ship.position, player.ship if is_out else null, ship if moored_at == null else null, captains_ships(), ocean, captain, delta)
	_keep_a_lookout(delta)


## Your crew shouts when something's floating nearby.
func _keep_a_lookout(delta: float) -> void:
	_lookout_rest -= delta
	var from := player.ship
	if _lookout_rest > 0.0 or from.mates.is_empty() or not player.is_aboard() or from.moored_at or skeletons.hunter(from):
		return
	var item := flotsam.spotted(from.position)
	if not item:
		return
	_lookout_rest = 30.0
	var angle := rad_to_deg(from.forward().signed_angle_to(item.position - from.position, Vector3.DOWN))
	var where := "dead ahead" if absf(angle) < 25.0 else "behind us" if absf(angle) > 135.0 else "off to the right" if angle > 0.0 else "off to the left"
	hud.say("\"Something floating, %s!\"" % where, Hud.PLAIN, 3.5)


func damage_ship(damage: float, jolt: float) -> void:
	ship.hurt(damage)
	sounds.play("wood", clampf(jolt, 0.4, 1.0), 0.8)
	_feel_a_hit(jolt)


func _feel_a_hit(jolt: float, vessel := ship) -> void:
	if is_on(vessel):
		_since_hit = 0.0
		player.shake(jolt)
		hud.flash()


func _on_ship_hit(target: Ship, _where: Vector3, shooter: Ship) -> void:
	_feel_a_hit(0.4, target)
	if target == ship:
		_explain_mending()
	elif is_on(shooter) and target is MerchantShip:
		hud.say("Hold your fire! That's a merchant ship.", Hud.BAD, 3.0)
	elif is_on(shooter) and party.owner_of(target):
		hud.say("Hold your fire! That's %s." % party.owner_of(target).called, Hud.BAD, 3.0)


func _on_sail_ripped(target: Ship, _where: Vector3) -> void:
	if is_on(target):
		hud.say("They've torn your sails! You're slower now.", Hud.BAD, 3.0)
	if target == ship:
		_explain_mending()


## The first time your ship gets hurt.
func _explain_mending() -> void:
	if not _knows_mending and carpenter.is_needed():
		_knows_mending = true
		if ship.mates.is_empty():
			hud.explain("She's got holes in her! Hold E next to one to nail a plank over it. Each one takes some wood.\nTorn sails slow her down. Sew them up with cloth at the foot of the mast.", 12.0)
		else:
			hud.explain("Press R to have %s mend the ship. That takes wood for the hull and cloth for the sails,\nand leaves one cannon with nobody behind it. You can nail planks on yourself as well." % ship.mates[ship.mender()].first_name(), 12.0)


## The sea gives back a treasure ship.
func _on_wreck_rose(wreck: SunkenWreck) -> void:
	wreck.wants_chest = _take_drowned_chest
	wreck.wants_piece = _take_key_piece
	var so_far: int = captain.stuff.get(Smithing.KEY_PIECE, 0)
	wreck.show_piece(so_far if so_far < Smithing.KEY_PIECES else -1)
	if state != State.PLAYING or dungeon.is_on or World.flat_distance(wreck.position, player.global_position) > DrownedShips.SEEN:
		return
	sounds.play_at("rumble", wreck.position, 1.2, 0.9)
	sounds.play_at("splash", wreck.position, 1.2, 0.5)
	hud.say("The sea's boiling! Something's coming up.", Hud.GOLD, 5.0)
	if not _knows_wrecks:
		_knows_wrecks = true
		hud.explain("An old treasure ship! She won't stay up for long. Stop next to her, jump in\nand swim over her rail at the low end.", 14.0)


func _on_wreck_groaned(wreck: SunkenWreck) -> void:
	if state == State.PLAYING and not dungeon.is_on and World.flat_distance(wreck.position, player.global_position) < 160.0:
		sounds.play_at("creak", wreck.position, 1.4, 0.6)
		hud.say("The wreck groans. She's about to go down again!", Hud.BAD, 5.0)


func _take_drowned_chest(wreck: SunkenWreck) -> void:
	if porter.yours:
		porter.refuse("Your arms are full. Put down what you're carrying first.")
	else:
		party.sea.empty_wreck(wreck)


## Whoever's there gets the small things that were in it.
func _on_wreck_emptied(wreck: SunkenWreck, by_you: bool) -> void:
	if by_you:
		var chest := Prize.make(Wares.DROWNED, wreck.chest_gold)
		chest.is_shared = Party.together
		if porter.hand_you(chest):
			hud.say("A drowned chest, worth %d gold\n%s" % [chest.worth, discoveries.empty_out(chest.worth)], Hud.GOLD, 4.0)
		else: # you've picked something else up in the meantime
			porter.leave(chest, Transform3D(Basis.IDENTITY, player.global_position))
	elif state == State.PLAYING and not dungeon.is_on and World.flat_distance(wreck.position, player.global_position) < Discoveries.SHARES:
		hud.say("There was something in it for you too.\n%s" % discoveries.empty_out(wreck.chest_gold), Hud.GOLD, 4.0)
	_save()


## A dead captain lets go of his piece of the key.
func _take_key_piece(wreck: SunkenWreck) -> void:
	wreck.show_piece(-1)
	captain.gather({Smithing.KEY_PIECE: 1} as Dictionary[Stuff, int])
	sounds.play("power", 0.8, 0.8)
	var so_far: int = captain.stuff[Smithing.KEY_PIECE]
	hud.say("A piece of an old key! %d of %d" % [so_far, Smithing.KEY_PIECES], Hud.GOLD, 5.0)
	hud.explain(["It's made of coral and silver, and it's been broken on purpose.", "The two pieces pull towards each other. There's one more.",
			"That's all of it. Now it needs an anvil, and %s." % ("your hammer" if Smithing.HAMMER in captain.gear else "a hammer that could mend it")][clampi(so_far - 1, 0, 2)], 9.0)
	_save()


## The burning ship comes up out of the sea.
func _on_ship_rose(enemy: SkeletonShip) -> void:
	if state != State.PLAYING or dungeon.is_on or enemy.distance_to(player.global_position) > 420.0:
		return
	hud.say("The sea's boiling. Something's coming up!", Hud.BAD, 4.0)
	player.shake(0.5)


func _on_noticed(enemy: SkeletonShip) -> void:
	if not is_on(enemy.prey):
		return
	hud.say("%s has seen you!" % enemy.patrol.title if enemy.patrol.has_a_name() else "Skeletons! They've spotted you.", Hud.BAD, 3.0)
	if not _knows_cannons:
		_knows_cannons = true
		if player.ship.mates.is_empty():
			hud.explain("You're on your own, so let go of the wheel and get behind a cannon with E.\nShe holds her course while you aim. Villages are safe water.", 14.0)
		else:
			hud.explain("Look out over the left or right side and click. Everyone in your crew fires one cannon.\nThe ring turns gold when they can hit. Villages are safe water.", 14.0)


## You've given the order to fire, but there's nobody to hear it.
func _on_unmanned(vessel: Ship) -> void:
	if not is_on(vessel) or vessel.moored_at:
		return
	if vessel.mates.is_empty():
		_hint("There's nobody at the cannons. Stand behind one and press E to fire it yourself.")
	else:
		_hint("Everyone's busy. Press R when you want them back at the cannons.")


func _on_skeleton_ship_sunk(enemy: SkeletonShip) -> void:
	if state != State.PLAYING or dungeon.is_on or player.ship.distance_to(enemy.position) > 260.0:
		return
	if enemy.victim and enemy.victim.hull > 0.0 and (ship in enemy.hit_by or player.ship in enemy.hit_by):
		var thanks := randi_range(30, 50)
		captain.gold += thanks
		_save()
		hud.say("\"Thank you, captain!\" The merchant pays you %d gold." % thanks, Hud.GOLD, 5.0)
	else:
		hud.say("She's going down, and something in the water is still glowing." if enemy.patrol.carries else "She's going down, and she's still smiling. That's Captain Bell's strongbox in the water!" if enemy.patrol.part == Quests.WIDOW else "She's going down! Grab what floats.", Hud.GOLD, 4.0)
		_lookout_rest = 6.0 # give you time to read that
	var sailors := player.ship.people.duplicate()
	for person: Person in sailors:
		person.pose = Person.Pose.CHEER
	await get_tree().create_timer(5.0, false).timeout
	for person in sailors:
		if is_instance_valid(person): # they might have left with a friend, or been changed at the shipwright's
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
	if is_on(ship):
		_hint("The wind turns against you. There's nothing but open sea out here.")
	return clampf(1.0 - past, 0.0, 1.0)


func _hint(text: String) -> void:
	if _hint_cooldown <= 0.0:
		_hint_cooldown = 6.0
		hud.say(text, Hud.PLAIN, 2.5)


## The ship you're on is sinking.
func _go_down(lost: Ship) -> void:
	var is_yours := lost == ship
	var friend := party.owner_of(lost)
	var whose := "Your ship" if is_yours else "%s's ship" % friend.called
	state = State.SINKING
	_put_away_pages()
	if is_yours:
		carpenter.stop()
	sounds.play("sinking")
	if not Party.together:
		battle.clear()
	hud.hide()
	player.hide()
	pause_menu.allowed = false
	menu_camera.make_current()
	_circled = lost
	_orbit = lost.heading + 2.4
	await get_tree().create_timer(SINKING_SECONDS).timeout
	if state != State.SINKING:
		return
	if not is_yours:
		open_spawn_menu("%s went down with you aboard." % whose)
		return
	var news := _lose_everything()
	_save()
	open_spawn_menu("Your ship went down, but the shipwrights have patched her up.%s" % news)


## Slowly moves the outside camera around a ship.
func _circle_ship(delta: float) -> void:
	_orbit += delta * 0.05
	var away := _circled.type.length * 1.5 + 14.0
	var target := Vector3(_circled.position.x, _circled.type.mast_height * 0.4, _circled.position.z)
	menu_camera.position = target + Vector3(sin(_orbit) * away, _circled.type.length * 0.22, cos(_orbit) * away)
	menu_camera.look_at(target)
	# Leave room for the menu on the left.
	menu_camera.h_offset = -away * 0.24 if state != State.SINKING else 0.0


# --- Pressing E -----------------------------------------------------------------------

func _update_action(delta: float) -> void:
	if _waiting > 0.0:
		_lie_there(delta)
		return
	var before := _spot
	_action = Callable()
	_spot = null
	var text := ""
	if anvil.is_on and not anvil.is_cooling() and not player.is_reading:
		text = "Leave it for now"
		_action = _stop_forging
	elif not player.frozen:
		match player.mode:
			Player.Mode.WHEEL: text = _wheel_action()
			Player.Mode.DECK: text = _deck_action()
			Player.Mode.FOOT: text = _foot_action()
			Player.Mode.GUN:
				text = "Step away from the cannon" if player.at_gun_for < 5.0 else "" # it'd be in the way
				_action = player.leave_gun

	if is_instance_valid(before) and before != _spot and _held > 0.0:
		before.held.emit(0.0) # you walked away
	if _spot and _spot.hold > 0.0:
		var spot := _spot
		# With a shovel in your hands, clicking digs as well.
		var pressed := Input.is_action_pressed("use") or spot.shovel and fighter.is_holding(Outfit.Item.SHOVEL) and Input.is_action_pressed("fire")
		_held = _held + delta if pressed and before == spot else 0.0
		spot.held.emit(minf(_held / spot.hold, 1.0))
		player.digging = spot.shovel and _held > 0.0
		player.nailing = spot.hammer and _held > 0.0
		hud.offer(text, _held / spot.hold)
		if _held >= spot.hold:
			_held = 0.0
			player.digging = false
			player.nailing = false
			spot.used.emit()
		return
	_held = 0.0
	player.digging = false
	player.nailing = false
	hud.offer(text, anvil.progress() if text != "" and anvil.is_on else 0.0)
	if _action.is_valid() and Input.is_action_just_pressed("use") and Engine.get_process_frames() > _page_closed + 1:
		_action.call()


func _wheel_action() -> String:
	_action = player.leave_wheel
	var vessel := player.ship
	if vessel.moored_at:
		return ""
	for village in villages():
		var to := village.harbor() - vessel.position
		if Vector2(to.x, to.z).length() < MOORING_RANGE:
			if vessel.speed > MOORING_SPEED:
				if vessel.velocity().dot(to) > 0.0:
					_hint("Slow down to moor at %s" % village.island.display_name)
				return ""
			_action = _moor.bind(village) if vessel == ship else party.orders.moor.bind(vessel, village)
			return "Moor at %s" % village.island.display_name
	return ""


func _deck_action() -> String:
	var vessel := player.ship
	var feet := vessel.to_local(player.global_position)
	if porter.yours and Totems.is_one(porter.yours.prize.good) and vessel.totem_rail and (vessel.totem_rail.distance_to(feet) < 1.6 or _is_by_the_stores(feet)):
		var whose := party.owner_of(vessel)
		if vessel == ship or whose:
			_action = porter.put_away if vessel == ship else party.loads.offer.bind(whose)
			return "Set the %s in its place" % porter.yours.prize.describe() + ("" if vessel == ship else " on %s's ship" % whose.called)
	elif porter.yours and vessel != ship and _is_by_the_stores(feet):
		var friend := party.owner_of(vessel)
		if friend:
			_action = party.loads.offer.bind(friend)
			return "Put the %s %s" % [porter.yours.prize.describe(), ("in %s's hold" if porter.yours.prize.good.kind == Good.Kind.CARGO else "on %s's shelves") % friend.called]
	elif porter.yours and vessel == ship and _is_by_the_stores(feet):
		_action = porter.put_away
		if porter.yours.prize.good.kind == Good.Kind.CARGO:
			return "Stow the %s in the hold" % porter.yours.prize.describe()
		return "Put the %s on the shelves" % porter.yours.prize.describe()
	if vessel == ship and doorman.is_knocking() and World.flat_distance(feet, doorman.at_the_ladder()) < 2.1:
		_action = doorman.answer
		return "See who's knocking"
	var job := "" if porter.yours else _mending_action(vessel)
	if job != "":
		return job
	if feet.distance_to(vessel.model.eye - Vector3.UP * Player.EYES) < 1.7:
		var owner_of_it := party.owner_of(vessel)
		if party.helmsman(vessel) or owner_of_it and owner_of_it.place == Mate.Place.AWAY:
			return ""
		_action = func() -> void:
			if vessel == ship:
				ship.anchored = moored_at != null
			porter.put_down() # you need both hands
			player.take_wheel()
		return "Take the wheel"
	if not porter.yours and vessel == ship and _is_by_the_stores(feet) and captain.shelves.any(_is_strongbox) and moored_at:
		_action = _take_strongbox
		return "Take Captain Bell's strongbox off the shelf"
	var ladder := _ladder_over_the_side(vessel, feet)
	if ladder:
		_action = player.take_hold.bind(ladder, true)
		return "Climb down the ladder"
	if porter.yours:
		return _put_down_action()
	var burden := porter.on_deck()
	if burden:
		_action = porter.reach_for.bind(burden)
		return "Pick up the %s" % burden.prize.describe()
	if vessel == ship and ship.stations == 0.0:
		for i in mini(ship.mates.size(), ship.people.size()):
			var face := ship.people[i].global_position + Vector3.UP * 1.5 - player.camera.global_position
			if face.length() < 2.0 and player.look_direction().dot(face.normalized()) > 0.9:
				_action = _chat.bind(ship.mates[i], ship.people[i])
				return "Talk to %s" % ship.mates[i].first_name()
	return _gun_action(vessel, feet)


## A hole in the deck that you're looking at, or the foot of the mast when the sails are torn.
func _mending_action(vessel: Ship) -> String:
	if not vessel.breaches:
		return ""
	var spot := _nearest_spot(vessel.breaches)
	if not spot or player.look_direction().dot((spot.global_position - player.camera.global_position).normalized()) < (0.45 if spot.hammer else 0.75):
		return ""
	var what := Captain.WOOD if spot.hammer else Captain.SAILCLOTH
	if vessel == ship and captain.supplies[what] == 0:
		_action = _hint.bind("You need %s for that. Traders sell it, and it washes up on islands." % ("wood" if spot.hammer else "sailcloth"))
		return spot.prompt
	_spot = spot
	return spot.prompt


func _gun_action(vessel: Ship, feet: Vector3) -> String:
	var cannons := vessel.model.cannons
	var best: Cannons.Gun = null
	var closest := GUN_REACH
	for gun in cannons.guns:
		var away := Vector2(cannons.stand(gun).x - feet.x, cannons.stand(gun).z - feet.z).length()
		if away < closest and gun not in vessel.held and player.look_direction().dot(vessel.global_basis.x * gun.side) > 0.35:
			closest = away
			best = gun
	if not best:
		return ""
	_action = _man_gun.bind(best)
	return "Take the cannon"


func _man_gun(gun: Cannons.Gun) -> void:
	player.man_gun(gun)
	sounds.play("step_wood")
	if not _knows_guns:
		_knows_guns = true
		hud.explain("Look around to aim. The ring shows where the ball will come down, so aim ahead of ships that move.\nClick to fire. It loads again as long as you stay behind it. E steps away.", 12.0)


## You or a friend have finished nailing a plank on your ship.
func _nail(place: int) -> void:
	if not carpenter.nail(place):
		_say_aboard("There's no wood left.")


func _sew() -> void:
	if not carpenter.sew():
		_say_aboard("There's no sailcloth left.")


## Tells everyone who's on your ship.
func _say_aboard(text: String) -> void:
	party.orders.say(text)
	if is_on(ship):
		hud.say(text, Hud.BAD, 3.0)


## The ladder you're next to on deck, if you're looking out over the side and there isn't a gangplank there.
func _ladder_over_the_side(vessel: Ship, feet: Vector3) -> Ladder:
	for ladder in vessel.model.ladders:
		var out := ladder.global_basis.z
		if ladder.is_in_use() and World.flat_distance(feet, ladder.position + ladder.basis * ladder.landing) < 0.8 and player.look_direction().dot(out) > 0.35:
			return ladder
	return null


func _take_strongbox() -> void:
	for prize: Prize in captain.shelves.filter(_is_strongbox):
		captain.shelves.erase(prize)
		porter.hand_you(prize)
		_save()
		return


## Next to the shelves or the hatch.
func _is_by_the_stores(feet: Vector3) -> bool:
	var vessel := player.ship
	return vessel.shelves != null and vessel.shelves.distance_to(feet) < 1.5 or feet.distance_to(vessel.model.hatch) < 1.7


func _put_down_action() -> String:
	_action = porter.put_down
	return "Put down the %s" % porter.yours.prize.describe()


## Ladders that you can get hold of from the bottom.
func _ladder_action() -> String:
	var feet := player.global_position
	var ladder := Ladder.nearest(feet, self)
	if ladder:
		_action = player.take_hold.bind(ladder)
		var friend := party.owner_of(ladder.vessel) if ladder.vessel else null
		return "Climb the ladder" if not ladder.vessel else "Climb aboard %s's ship" % friend.called if friend else "Climb aboard"
	for vessel in captains_ships():
		if player.swimming and vessel.hull > 0.0 and vessel.distance_to(feet) < vessel.type.beam * 0.5 + 1.2:
			_hint("There's a ladder halfway along each side of the ship.")
	return ""


func _foot_action() -> String:
	var spot := _nearest_spot()
	if spot and spot.is_urgent:
		_spot = spot
		return spot.prompt
	var text := _ladder_action()
	if text != "":
		return text
	if not spot:
		return _put_down_action() if porter.yours else ""
	_spot = spot
	_action = spot.used.emit
	if spot in _beds:
		return "Rest until nightfall" if _is_early() else "Rest until morning"
	return spot.prompt


## The closest thing you can use, favouring whatever you're looking at.
## Somebody's got something to tell you. `then` happens once you've heard it.
func _play_scene(who: Local, lines: Array[Tale.Line], then := Callable()) -> void:
	var id: String = quests.tellers.find_key(who) if who is Storyteller else "them"
	cutscene.play(lines, {id.to_upper(): who.person} as Dictionary[String, Person], {id.to_upper(): who.called} as Dictionary[String, String], player, captain, then)


## Your crew has something to talk about while you're on deck. In words.txt, MAGS is Mags, or whoever joined first if she
## isn't there, MATE is the next one, and TULL is the doorman, who might only just have climbed on board.
func _play_aboard(title: String, names: Dictionary, then: Callable, guest: Person = null) -> void:
	var cast: Dictionary[String, Person] = {}
	var called: Dictionary[String, String] = {}
	var parts: Array[String] = ["MAGS", "MATE"]
	for first: bool in [true, false]: # Mags goes before the rest
		for i in mini(ship.mates.size(), ship.people.size()):
			var mate := ship.mates[i]
			if (mate.id == Opening.GUIDE) == first and mate.id != Shipmate.DOORMAN and parts:
				var role: String = parts.pop_front()
				cast[role] = ship.people[i]
				called[role] = mate.called
	var him := guest if guest else ship.doorman()
	if him:
		cast["TULL"] = him
		called["TULL"] = Shipmate.of(Shipmate.DOORMAN).called
	var lines := Tale.scene(title, names).filter(func(line: Tale.Line) -> bool: return line.who in ["", Cutscene.YOU] or cast.has(line.who))
	var speakers := lines.map(func(line: Tale.Line) -> String: return line.who)
	for role: String in cast.keys():
		if role not in speakers: # they've got something else to do
			cast.erase(role)
	if "TULL" in speakers: # it's his scene
		var order: Dictionary[String, Person] = {"TULL": cast["TULL"]}
		order.merge(cast)
		cast = order
	if not ship.moored_at:
		ship.anchored = true
	cutscene.play(lines, cast, called, player, captain, then)
	if guest:
		cutscene.ended.connect(guest.queue_free, CONNECT_ONE_SHOT)


## Nobody near your ship is looking for a fight.
func _is_quiet() -> bool:
	return ship.stations == 0.0 and not skeletons.ships().any(func(enemy: Ship) -> bool: return enemy.hull > 0.0 and not enemy.is_under_water() and enemy.distance_to(ship.position) < 190.0)


## One of your crew's got a moment.
func _chat(mate: Shipmate, person: Person) -> void:
	var title := "%s.%s" % [mate.id, "village" if moored_at and mate.id == Shipmate.DOORMAN and ship.is_looking_for_home else "deck"]
	var line: Tale.Line = Tale.scene(title).pick_random()
	cutscene.play([line] as Array[Tale.Line], {mate.id.to_upper(): person} as Dictionary[String, Person], {mate.id.to_upper(): mate.called} as Dictionary[String, String], player, captain)


## Somebody new on board.
func _take_on(mate: Shipmate) -> void:
	captain.take_on(mate)
	folk.see_off(mate.id)
	_refit()
	opening.took_on(mate)
	sounds.play("bell")
	hud.say("%s has joined your crew." % mate.called, Hud.GOLD, 5.0)
	hud.explain(Tale.page("knack.%s" % mate.id), 12.0)
	_save()


func _nearest_spot(on: Node = null) -> Spot:
	var best: Spot = null
	var best_score := INF
	var look := player.look_direction()
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		var to := spot.global_position - player.global_position
		if on and not on.is_ancestor_of(spot) or not on and spot.get_parent() is Breaches:
			continue
		if not spot.enabled or to.length() > spot.reach or not spot.is_visible_in_tree() or spot.shovel and porter.yours:
			continue
		var facing := (look * Vector3(1, 0, 1)).normalized().dot((to * Vector3(1, 0, 1)).normalized())
		var score := to.length() - 2.0 * facing - (1000.0 if spot.is_urgent else spot.pull)
		if score < best_score:
			best_score = score
			best = spot
	return best


func _say_youre_in(village: Village, berth: int) -> void:
	hud.say("Welcome to %s." % village.island.display_name, Hud.GOLD, 3.0)
	if berth >= Village.PIER_BERTHS:
		hud.explain("The pier's full, so you're at anchor.\nClimb down the ladder and swim across. There are ladders on the pier too.", 9.0)
	elif not _knows_the_plank:
		_knows_the_plank = true
		hud.explain("The gangplank's out. It's halfway along the side of the ship.", 7.0)


## Ties up your ship, whoever's at the wheel.
func _moor(village: Village) -> void:
	party.orders.say_mooring(village, _free_berth(village))
	if not is_on(ship): # a friend's bringing her in, so wait until they can't see
		await get_tree().create_timer(CURTAIN).timeout
		_tie_up(village)
		return
	_behind_curtain(func() -> void:
		_tie_up(village)
		sounds.play("bell")
		if player.mode == Player.Mode.WHEEL:
			player.leave_wheel()
		if not Party.together:
			flotsam.clear()
		_say_youre_in(village, ship.berth))


# --- Menus ----------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal") and state == State.PLAYING and not player.frozen:
		open_journal()
	elif event.is_action_pressed("map") and state == State.PLAYING and not player.frozen:
		pause_menu.allowed = false
		sounds.play("paper")
		if dungeon.is_on:
			dungeon_map.open(dungeon, player.global_position, _bearing())
		else:
			map_screen.open(world, captain, player.global_position, _bearing(), ship.position, is_on(ship), _how_long_until_night())


func _open_market(village: Village) -> void:
	_stop_for_a_shop()
	market.open(captain, village, porter, moored_at == village)


func _open_map_shop() -> void:
	_stop_for_a_shop()
	map_shop.open(captain, world)


func _open_armory() -> void:
	_stop_for_a_shop()
	armory.open(captain, fighter.everything)


## You've picked something to make, so it's up to the anvil.
func _forge(recipe: Recipe) -> void:
	var village := _closest_village(player.global_position)
	_behind_curtain(func() -> void:
		fighter.take(Smithing.HAMMER)
		sounds.play("flames", 0.7)
		anvil.begin(village.global_transform * village.smith_spot, recipe)
		hud.explain("Click to bring the hammer down. Keep hitting it until it looks like something.", 8.0))


func _stop_forging() -> void:
	anvil.stop()
	hud.say("You put it back. Nothing's used up until it's finished.", Hud.PLAIN, 3.0)


func _on_forged(recipe: Recipe) -> void:
	captain.make(recipe)
	sounds.play("power")
	if recipe.gear:
		fighter.take(recipe.gear)
		hud.say("%s! %s." % [recipe.title(), recipe.note()], Hud.GOLD, 5.0)
		hud.explain("It's on your wheel now. Hold Q to choose it.", 7.0)
	if recipe.opens:
		hud.say("%s! %s." % [recipe.title(), recipe.note()], Hud.GOLD, 6.0)
	for local: Local in folk.everyone():
		if local.person.kind == Person.Kind.SMITH and local.global_position.distance_to(player.global_position) < 6.0:
			local.say(SMITH_LINES.pick_random(), 5.0)
	_save()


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
	var on := player.ship
	hud.show_ship(on, player.is_aboard())
	hud.show_mending(on)
	hud.show_wind(weather.wind, on, weather.tailwind(on))
	hud.show_captain(captain)
	hud.show_enemy(skeletons.hunter(on) if player.is_aboard() else null)
	hud.show_friends(party.mates)
	var fight := party.fights.yours()
	hud.show_health(fighter.health, not player.is_aboard() and (fighter.health < Fighter.FULL_HEALTH or fight != null))
	if fight:
		hud.show_fight(fight.threat, fight.wave, fight.left(), fight.boss())
	else:
		hud.show_fight(null)
	var marks := discoveries.compass_marks()
	marks.append_array(porter.compass_marks())
	marks.append_array(quests.compass_marks(player.global_position))
	marks.append_array(drowned.compass_marks(player.global_position))
	for village in villages():
		marks.append({"at": village.harbor(), "kind": Compass.Kind.VILLAGE, "label": village.island.display_name})
	for other: MerchantShip in merchants.ships():
		if other.hunter and other.distance_to(player.global_position) < 450.0:
			marks.append({"at": other.position, "kind": Compass.Kind.SHIP, "label": "Merchant in trouble"})
	for enemy: SkeletonShip in skeletons.ships():
		if enemy.distance_to(player.global_position) < (SEEN_BURNING if enemy.patrol.is_burning else 450.0 if enemy.mood == SkeletonShip.Mood.HUNT else 300.0):
			marks.append({"at": enemy.position, "kind": Compass.Kind.SKELETON, "label": enemy.patrol.title if enemy.patrol.has_a_name() else "Skeletons"})
	if player.is_aboard() and not on.moored_at:
		for item in flotsam.loot:
			if World.flat_distance(item.position, on.position) < Flotsam.SIGHT:
				marks.append({"at": item.position, "kind": Compass.Kind.LOOT, "label": "Something floating"})
	if not is_on(ship):
		marks.append({"at": ship.position, "kind": Compass.Kind.SHIP, "label": "Your ship"})
	marks.append_array(_friends_on_the_compass())
	if fight:
		for guardian in fight.standing():
			marks.append({"at": guardian.position, "kind": Compass.Kind.SKELETON, "label": ""})
	hud.compass.point(player.global_position, _bearing(), marks)


## Everyone who isn't right next to you.
func _friends_on_the_compass() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for mate in party.mates:
		var at := mate.whereabouts()
		if mate.is_known and mate.place != Mate.Place.AWAY and World.flat_distance(at, player.global_position) > 12.0:
			marks.append({"at": at, "kind": Compass.Kind.FRIEND, "label": mate.called})
	return marks


## Which way you're looking, in degrees clockwise from north.
func _bearing() -> float:
	var look := player.look_direction()
	return rad_to_deg(atan2(look.x, -look.z))


func _on_loot_taken(loot: Loot) -> void:
	if loot.supply:
		var count := ceili(loot.supply_count * (1.5 if ship.has_knack(Shipmate.Knack.NETS) else 1.0))
		hud.say("+%s" % loot.supply.count(captain.stock(loot.supply, count)), Hud.GOOD)
	if loot.gold_max > 0:
		var chest := Prize.chest(randi_range(loot.gold_min, loot.gold_max))
		captain.shelve(chest.duplicate())
		hud.say("A %s, worth %d gold. It's on your shelves.\n%s" % [chest.describe(), chest.worth, discoveries.empty_out(chest.worth)], Hud.GOLD, 4.0)
	if loot.good:
		if loot.good.kind == Good.Kind.CARGO:
			captain.stow(loot.good)
		else:
			var prize := Prize.make(loot.good)
			if not captain.shelve(prize):
				captain.pocket(prize)
		hud.say("+1 %s" % loot.good.display_name, Hud.GOOD)
	if loot.has_scroll:
		discoveries.open_bottle()
	if loot.opens:
		captain.take_scroll_to(loot.opens)
		sounds.play("power")
		hud.say("%s! Press M to read it." % loot.opens.scroll_title, Hud.GOLD, 6.0)
		hud.explain("It opens %s on %s. Bring your best weapons.\nWhat you find in there is only yours once you've carried it out." % [loot.opens.door, loot.opens.island], 14.0)
	_save()
