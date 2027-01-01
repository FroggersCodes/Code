class_name Orders
extends Node
## What you say to the crew when you're helping on a friend's ship. It's their ship, so it's their
## computer that does it.

signal told_to_fire(side: float, target: Ship, spot: Vector3)
signal told_to_fire_one(gun: Cannons.Gun, velocity: Vector3) # they've aimed it themselves
signal told_to_mend
signal has_nailed(place: int) # they've mended something on your ship
signal has_sewn
signal told_to_moor(village: Village)
signal is_mooring(ship: Ship, village: Village, berth: int) # a friend's ship is about to tie up
signal heard(text: String) # the crew of the ship you're on said something

const LONGEST := 120 # letters

var _party: Party
var _ship: Ship


func set_up(party: Party, ship: Ship) -> void:
	_party = party
	_ship = ship


# --- Telling their crew ---------------------------------------------------------------

func fire(ship: Ship, side: float, target: Ship, spot: Vector3) -> void:
	_fire.rpc_id(_party.owner_of(ship).id, side, _party.sea.number_of(target), spot)


func fire_one(ship: Ship, gun: Cannons.Gun, velocity: Vector3) -> void:
	_fire_one.rpc_id(_party.owner_of(ship).id, gun.side, gun.number, velocity)


func nail(ship: Ship, place: int) -> void:
	_nail.rpc_id(_party.owner_of(ship).id, place)


func sew(ship: Ship) -> void:
	_sew.rpc_id(_party.owner_of(ship).id)


func mend(ship: Ship) -> void:
	_mend.rpc_id(_party.owner_of(ship).id)


func moor(ship: Ship, village: Village) -> void:
	_moor.rpc_id(_party.owner_of(ship).id, _villages().find(village))


@rpc("any_peer", "call_remote", "reliable")
func _fire(side: float, target: int, spot: Vector3) -> void:
	if _is_on_your_ship() and is_finite(side) and spot.is_finite():
		told_to_fire.emit(-1.0 if side < 0.0 else 1.0, _party.sea.ship_of(target), spot)


@rpc("any_peer", "call_remote", "reliable")
func _fire_one(side: float, number: int, velocity: Vector3) -> void:
	var gun := _ship.model.cannons.find(side, number) if is_finite(side) else null
	if _is_on_your_ship() and gun and velocity.is_finite():
		told_to_fire_one.emit(gun, velocity.limit_length(Battle.SPEED))


@rpc("any_peer", "call_remote", "reliable")
func _nail(place: int) -> void:
	if _is_on_your_ship():
		has_nailed.emit(place)


@rpc("any_peer", "call_remote", "reliable")
func _sew() -> void:
	if _is_on_your_ship():
		has_sewn.emit()


@rpc("any_peer", "call_remote", "reliable")
func _mend() -> void:
	if _is_on_your_ship():
		told_to_mend.emit()


@rpc("any_peer", "call_remote", "reliable")
func _moor(village: int) -> void:
	if _is_on_your_ship() and village >= 0 and village < _villages().size():
		told_to_moor.emit(_villages()[village])


# --- Telling whoever's on your ship ---------------------------------------------------

## Your ship's about to tie up, so friends who are on it can close their eyes for a moment as well.
func say_mooring(village: Village, berth: int) -> void:
	if Party.together:
		_mooring.rpc(_villages().find(village), berth)


## Something your crew says that everyone aboard should hear.
func say(text: String) -> void:
	for mate in _party.aboard(_ship):
		_said.rpc_id(mate.id, text)


@rpc("any_peer", "call_remote", "reliable")
func _mooring(village: int, berth: int) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	if mate and village >= 0 and village < _villages().size():
		is_mooring.emit(mate.ship, _villages()[village], clampi(berth, 0, Village.BERTHS - 1))


@rpc("any_peer", "call_remote", "reliable")
func _said(text: String) -> void:
	if _party.mate_of(multiplayer.get_remote_sender_id()):
		heard.emit(text.left(LONGEST))


func _is_on_your_ship() -> bool:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	return mate != null and mate.on == _ship


func _villages() -> Array[Node]:
	return get_tree().get_nodes_in_group("villages")
