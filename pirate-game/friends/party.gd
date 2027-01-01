class_name Party
extends Node
## Everyone you're playing with. One of you hosts and the others' computers connect to theirs. Every
## computer looks after its own captain and ship, and tells the rest what they're up to.

signal changed # somebody came or went, or changed their name
signal joined(mate: Mate)
signal left(mate: Mate)
signal got_in # to the game you wanted to join
signal turned_away(reason: String)
signal broken_up(reason: String) # the game you were in has ended
signal heard(news: String) # something a friend did that everyone should know about
signal helped_up(by: Mate) # you were lying on the ground

enum State { ALONE, KNOCKING, HOSTING, VISITING }

## Goes up when an older copy of the game wouldn't understand this one any more.
const VERSION := 3
const PORT := 28455
const PORTS := 4 # how many to try, in case something else is using the first one
const MOST := 4 # captains, counting you
const PATIENCE := 8.0 # seconds
const HICCUP := 20 # seconds somebody can be out of touch before they're gone. Their computer could just be busy.
const BEAT := 0.05 # seconds between one piece of news and the next
const LONGEST_NAME := 16
const HOST := 1

## True while there's at least one friend here. Nothing should stop the game or slow it down then.
static var together := false

var state := State.ALONE
var mates: Array[Mate] = []
## The host gives everyone a number from 0 to 3. Theirs is 0.
var seat := 0
var port := PORT
## Where you are, for your friends.
var place := Mate.Place.AWAY
## The Kittiwake. It isn't anybody's ship, but you can walk about on it.
var ghost: Ship
var delves: Array[Delve] = [] # every dungeon there is, in the same order for everyone

var _player: Player
var _fighter: Fighter
var _captain: Captain
var _ship: Ship
var _ships: Array[ShipType] = []
var _seats: Dictionary[int, int] = {} # which seat the host gave to who
var _next_beat := 0.0
var _knocked_at := 0.0
var _net: SceneMultiplayer

@onready var fleet: Node3D = $Fleet # friends' ships, which are hidden while you're under the mountain
@onready var people: Node3D = $People
@onready var sea: SharedSea = $Sea
@onready var orders: Orders = $Orders
@onready var fights: SharedFights = $Fights
@onready var digs: SharedDigs = $Digs
@onready var loads: SharedLoads = $Loads
@onready var trip: SharedTrip = $Trip
@onready var tale: SharedTale = $Tale
@onready var neighbours: Neighbours = $Neighbours
@onready var front_door: FrontDoor = $FrontDoor


func set_up(player: Player, ship: Ship, fighter: Fighter, captain: Captain, ships: Array[ShipType]) -> void:
	_player = player
	_ship = ship
	_fighter = fighter
	_captain = captain
	_ships = ships
	orders.set_up(self, ship)
	_net = multiplayer
	_net.auth_callback = _hear_knock
	_net.auth_timeout = PATIENCE
	_net.peer_authenticating.connect(_knock)
	_net.peer_authentication_failed.connect(func(id: int) -> void: _seats.erase(id))
	_net.peer_connected.connect(_on_arrived)
	_net.peer_disconnected.connect(_on_gone)
	_net.connection_failed.connect(_turn_away.bind("Nobody answered."))
	_net.server_disconnected.connect(_on_host_gone)


func _exit_tree() -> void:
	together = false
	if _net and _net.multiplayer_peer is ENetMultiplayerPeer:
		_net.multiplayer_peer.close()
		_net.multiplayer_peer = OfflineMultiplayerPeer.new()


## True if this computer looks after the skeletons, the merchants and the weather.
func runs_the_sea() -> bool:
	return state != State.VISITING


# --- Getting together -----------------------------------------------------------------

## Lets friends join you. Returns false if this computer won't allow it.
func host() -> bool:
	leave()
	for i in PORTS:
		if not _is_free(PORT + i):
			continue
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(PORT + i, MOST + 1) != OK: # one more, so it can say sorry when it's full
			continue
		port = PORT + i
		seat = 0
		state = State.HOSTING
		_net.multiplayer_peer = peer
		neighbours.answer_with(func() -> Array: return [port, mates.size() + 1, _captain.nickname])
		changed.emit()
		return true
	return false


## Asks to join the game at an address. got_in or turned_away says how it went.
func join(address: String, at_port := PORT) -> void:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, at_port) != OK:
		_turn_away("That address doesn't work.")
		return
	port = at_port
	state = State.KNOCKING
	_knocked_at = Track.clock()
	_net.multiplayer_peer = peer
	changed.emit()


## Goes back to playing alone. Nobody else notices much if you're only visiting.
func leave() -> void:
	if state == State.ALONE:
		return
	var was_together := state != State.KNOCKING
	var was_visiting := state == State.VISITING
	state = State.ALONE
	neighbours.stop_answering()
	front_door.shut()
	if _net.multiplayer_peer is ENetMultiplayerPeer:
		_net.multiplayer_peer.close()
	_net.multiplayer_peer = OfflineMultiplayerPeer.new()
	_seats.clear()
	for mate: Mate in mates.duplicate():
		_say_goodbye(mate)
	seat = 0
	if was_together:
		sea.take_over()
	if was_visiting:
		loads.take_over()
	changed.emit()


static func _is_free(at_port: int) -> bool:
	var probe := PacketPeerUDP.new()
	var is_free := probe.bind(at_port) == OK
	probe.close()
	return is_free


## Names go on tags over people's heads, so they can't be too long or have anything strange in them.
static func tidy(called: String) -> String:
	var clean := ""
	for letter in called.strip_edges():
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127 and letter != "|" and clean.length() < LONGEST_NAME:
			clean += letter
	return clean.strip_edges() if clean.strip_edges() != "" else "Nameless"


# --- Letting people in ----------------------------------------------------------------
# Before anybody can say anything else they have to get past the door. The visitor says which version
# of the game they have, and the host says either "WELCOME" or "SORRY".

func _knock(id: int) -> void:
	if state == State.KNOCKING and id == HOST:
		_net.send_auth(id, ("PIRATES|%d|%s" % [VERSION, _captain.nickname]).to_utf8_buffer())


func _hear_knock(id: int, said: PackedByteArray) -> void:
	var words := said.get_string_from_utf8().split("|", true, 2)
	if state == State.HOSTING and words[0] == "PIRATES" and words.size() == 3:
		var free := _free_seat()
		if int(words[1]) != VERSION:
			var is_old := int(words[1]) < VERSION
			_net.send_auth(id, ("SORRY|%s" % ("Your copy of the game is older than theirs. You both need the same one." if is_old else "Their copy of the game is older than yours. You both need the same one.")).to_utf8_buffer())
		elif free < 0:
			_net.send_auth(id, "SORRY|That crew's full.".to_utf8_buffer())
		else:
			_seats[id] = free
			_net.send_auth(id, ("WELCOME|%d" % free).to_utf8_buffer())
			_net.complete_auth(id)
	elif state == State.KNOCKING and id == HOST and words.size() >= 2:
		if words[0] == "WELCOME":
			seat = clampi(int(words[1]), 1, MOST - 1)
			_net.complete_auth(id)
		elif words[0] == "SORRY":
			_turn_away.call_deferred(words[1].left(120)) # it can't hang up in the middle of listening


func _free_seat() -> int:
	for each in range(1, MOST):
		if each not in _seats.values():
			return each
	return -1


func _turn_away(reason: String) -> void:
	if state == State.KNOCKING or state == State.ALONE:
		leave()
		turned_away.emit(reason)


func _on_arrived(id: int) -> void:
	if state == State.KNOCKING and id == HOST:
		state = State.VISITING
		sea.hand_over()
		loads.hand_over()
		got_in.emit()
		changed.emit()
	if state == State.HOSTING or id == HOST: # the only ones you're really connected to
		(_net.multiplayer_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(32, HICCUP * 1000, HICCUP * 1500)
	introduce(id)
	digs.tell(id)
	loads.tell(id)
	trip.tell(id)
	tale.tell(id)
	fights.catch_up(id)
	if state == State.HOSTING:
		sea.catch_up(id)


func _on_gone(id: int) -> void:
	_seats.erase(id)
	var mate := mate_of(id)
	if mate:
		_say_goodbye(mate)
		changed.emit()


func _on_host_gone() -> void:
	var host_mate := mate_of(HOST)
	var reason := "%s has stopped hosting. You're sailing alone now." % (host_mate.called if host_mate else "The host")
	leave()
	broken_up.emit(reason)


func _say_goodbye(mate: Mate) -> void:
	mates.erase(mate)
	together = not mates.is_empty()
	sea.forget(mate.ship)
	fights.forget(mate)
	digs.forget(mate)
	loads.forget(mate)
	trip.forget(mate)
	left.emit(mate)
	mate.ship.queue_free()
	mate.queue_free()


## Tells one friend, or all of them, who you are and what you sail. Also for when you've changed something.
func introduce(id := 0) -> void:
	if state == State.ALONE or state == State.KNOCKING:
		return
	var upgrades := _captain.upgrades
	var about := [seat, _captain.nickname, _captain.look, _ships.find(_captain.ship), _captain.paint, _captain.cloth, upgrades.hull, upgrades.sails, upgrades.guns]
	if id == 0:
		_meet.rpc.callv(about)
	else:
		_meet.rpc_id.callv([id] + about)


@rpc("any_peer", "call_remote", "reliable")
func _meet(their_seat: int, called: String, look: int, vessel: int, paint: Color, cloth: Color, hull: int, sails: int, guns: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	var mate := mate_of(id)
	var is_new := mate == null
	if is_new:
		if their_seat < 0 or their_seat >= MOST or their_seat == seat or mates.any(func(other: Mate) -> bool: return other.seat == their_seat):
			return
		mate = Mate.new()
		mate.id = id
		mate.seat = their_seat
		mate.name = "Mate%d" % their_seat
		mate.gear = _fighter.everything
		mate.trip = trip
		mate.ship = preload("res://ship/ship.tscn").instantiate()
		mate.ship.name = "Ship%d" % their_seat
		mate.ship.crew = Ship.Crew.SAILORS
		mate.ship.type = _ships[clampi(vessel, 0, _ships.size() - 1)]
		mate.ship.is_copy = true
		mate.ship.has_shelves = true
		mate.ship.hide() # until we know where it is
		fleet.add_child(mate.ship)
		people.add_child(mate)
		mates.append(mate)
		mates.sort_custom(func(a: Mate, b: Mate) -> bool: return a.seat < b.seat)
		mate.helped.connect(func() -> void: _help.rpc_id(id))
		fights.welcome(mate)
	mate.called = tidy(called)
	mate.look = posmod(look, Person.LOOKS[Person.Kind.CAPTAIN])
	mate.ship.hull_level = clampi(hull, 0, 3)
	mate.ship.sail_level = clampi(sails, 0, 3)
	mate.ship.gun_level = clampi(guns, 0, 3)
	mate.ship.refit(_ships[clampi(vessel, 0, _ships.size() - 1)], paint, cloth)
	together = true
	if is_new:
		joined.emit(mate)
	changed.emit()


# --- Finding people and ships ---------------------------------------------------------

func mate_of(id: int) -> Mate:
	for mate in mates:
		if mate.id == id:
			return mate
	return null


func mate_in(their_seat: int) -> Mate:
	for mate in mates:
		if mate.seat == their_seat:
			return mate
	return null


## Whose ship it is, or null if it's yours or nobody's.
func owner_of(ship: Ship) -> Mate:
	for mate in mates:
		if mate.ship == ship:
			return mate
	return null


func your_ship() -> Ship:
	return _ship


## A number for the deck somebody's on: a captain's seat, or MOST if it's the Kittiwake. -1 isn't either.
func deck_of(ship: Ship) -> int:
	return MOST if ghost and ship == ghost else seat_of(ship)


func ship_with_deck(number: int) -> Ship:
	return ghost if number == MOST else ship_in(number)


## The seat of a captain's ship, or -1 if it isn't one.
func seat_of(ship: Ship) -> int:
	if ship == _ship:
		return seat
	var mate := owner_of(ship)
	return mate.seat if mate else -1


func ship_in(their_seat: int) -> Ship:
	if their_seat == seat:
		return _ship
	var mate := mate_in(their_seat)
	return mate.ship if mate else null


## Friends' ships that you can see.
func ships() -> Array[Ship]:
	var list: Array[Ship] = []
	for mate in mates:
		if mate.ship.visible:
			list.append(mate.ship)
	return list


## Your friends who are on a ship.
func aboard(ship: Ship) -> Array[Mate]:
	return mates.filter(func(mate: Mate) -> bool: return mate.place == Mate.Place.WORLD and mate.on == ship)


## Whoever else has the wheel of a ship, or null.
func helmsman(ship: Ship) -> Mate:
	for mate in aboard(ship):
		if mate.doing == Mate.Doing.STEERING:
			return mate
	return null


## Where all your friends are looking from. Nothing should appear out of nowhere in front of them.
func eyes() -> PackedVector3Array:
	var spots := PackedVector3Array()
	for mate in mates:
		spots.append(mate.global_position if mate.place == Mate.Place.WORLD else mate.ship.position)
	return spots


## The berths at a village that friends' ships are in.
func taken_berths(village: Village) -> Array[int]:
	var taken: Array[int] = []
	for mate in mates:
		if mate.ship.moored_at == village:
			taken.append(mate.ship.berth)
	return taken


# --- Every frame ----------------------------------------------------------------------

func _process(_delta: float) -> void:
	if state == State.KNOCKING and Track.clock() - _knocked_at > PATIENCE:
		_turn_away("Nobody answered.")


## Puts friends' ships where they are. Called once yours has moved.
func move_ships(ocean: Ocean, delta: float) -> void:
	for mate in mates:
		mate.move_ship(ocean, delta)
	if state == State.VISITING:
		sea.move_ships()


## Puts friends where they are, once every ship has moved, and tells them all about you.
func move_people(delta: float) -> void:
	for mate in mates:
		mate.move(ship_with_deck(mate.deck) if mate.deck >= 0 else null, delta)
		mate.ship.has_bell = mate.lacks & SharedTale.Part.BELL != 0
		mate.visible = mate.visible and (mate.place == Mate.Place.DUNGEON) == (place == Mate.Place.DUNGEON)
		_bump_into(mate, delta)
	fights.update(delta)
	_next_beat -= delta
	if _next_beat > 0.0 or mates.is_empty():
		return
	_next_beat = maxf(_next_beat + BEAT, 0.0)
	_news.rpc(Track.clock(), _describe_you(), Mate.describe_ship(_ship))
	fights.tell()
	trip.tell_followers()
	if state == State.HOSTING:
		sea.tell()


## You don't walk right through your friends. They get pushed the other way on their own computer.
func _bump_into(mate: Mate, delta: float) -> void:
	if not mate.visible or not mate.is_standing() or _player.frozen or _player.has_fallen:
		return
	var apart := _player.global_position - mate.global_position
	if absf(apart.y) > 1.5:
		return
	apart.y = 0.0
	var gap := Player.ELBOWS - apart.length()
	if gap > 0.0:
		var way := apart.normalized() if apart.length() > 0.02 else Vector3.RIGHT if seat < mate.seat else Vector3.LEFT
		var step := way * minf(gap, Player.SHOVE * delta)
		if trip.is_safe_step(step):
			_player.step_aside(step)


func _describe_you() -> PackedFloat32Array:
	var lacks := 0
	for i in delves.size():
		if not _captain.scroll_to(delves[i]):
			lacks |= 1 << i
	lacks |= tale.your_parts()
	return Mate.describe(place, _player, deck_of(_player.ship), _fighter, lacks)


## True if one of your friends still needs the scroll to a dungeon.
func lacks_scroll(delve: Delve) -> bool:
	return mates.any(func(mate: Mate) -> bool: return mate.lacks & 1 << delves.find(delve) != 0)


@rpc("any_peer", "call_remote", "unreliable")
func _news(stamp: float, about_them: PackedFloat32Array, about_ship: PackedFloat32Array) -> void:
	var mate := mate_of(multiplayer.get_remote_sender_id())
	if mate and is_finite(stamp):
		mate.hear(stamp, about_them, about_ship)


## A friend's got you by the arm.
@rpc("any_peer", "call_remote", "reliable")
func _help() -> void:
	var mate := mate_of(multiplayer.get_remote_sender_id())
	if mate:
		helped_up.emit(mate)
