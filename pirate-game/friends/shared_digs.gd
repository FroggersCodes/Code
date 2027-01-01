class_name SharedDigs
extends Node
## Everyone can see the Xs from everyone's scrolls, and dig there. Whoever's close by when the chest comes up gets
## as much as they would have on their own, and so does the owner of the scroll.

## The numbers in a row about a scroll.
enum Row { ISLAND, X, Y, Z, LEVEL, IS_SAFE }

const ISLANDS := 64 # an X goes by the number of its island, and this much more for every seat
const BIT := 0.06 # how much of the digging is worth telling about

var _party: Party
var _discoveries: Discoveries
var _world: World
var _captain: Captain
var _scrolls: Dictionary[int, Array] = {} # what your friends are carrying, by their seats
var _told := 0.0 # how far you were when you last said so


func set_up(party: Party, discoveries: Discoveries, world: World, captain: Captain) -> void:
	_party = party
	_discoveries = discoveries
	_world = world
	_captain = captain
	discoveries.marked.connect(tell)
	discoveries.dug.connect(_on_dug)
	discoveries.opened.connect(func(treasure: Treasure) -> void:
		if Party.together:
			_opened.rpc(number_of(treasure)))


# --- Which X is which -----------------------------------------------------------------

## Nobody ever has two scrolls for the same island. It's -1 for nothing.
func number_of(treasure: Treasure) -> int:
	if not is_instance_valid(treasure):
		return -1
	var seat := _party.seat if treasure.whose == Skirmish.YOU else treasure.whose
	return seat * ISLANDS + _world.islands.find(treasure.island)


func treasure_of(number: int) -> Treasure:
	if number < 0 or number % ISLANDS >= _world.islands.size():
		return null
	@warning_ignore("integer_division")
	var seat := number / ISLANDS
	return _discoveries.treasure_on(_world.islands[number % ISLANDS], Skirmish.YOU if seat == _party.seat else seat)


# --- Whose scrolls lead where ---------------------------------------------------------

## Tells one friend, or all of them, which scrolls you've got.
func tell(id := 0) -> void:
	if id == 0 and not Party.together:
		return
	var rows := PackedFloat32Array()
	for scroll in _captain.scrolls:
		var island := _world.island_named(scroll.island)
		var treasure := _discoveries.treasure_on(island, Skirmish.YOU)
		rows.append_array([_world.islands.find(island), scroll.spot.x, scroll.spot.y, scroll.spot.z, scroll.level, float(treasure != null and treasure.is_safe)])
	if id == 0:
		_have.rpc(rows)
	else:
		_have.rpc_id(id, rows)


func forget(mate: Mate) -> void:
	var none: Array[Scroll] = []
	_scrolls.erase(mate.seat)
	_discoveries.mark(mate.seat, none)


@rpc("any_peer", "call_remote", "reliable")
func _have(rows: PackedFloat32Array) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	var length := Row.size()
	if not mate or rows.size() % length != 0 or rows.size() > length * (Captain.MAX_SCROLLS + 1) or not Track.makes_sense(rows, rows.size()):
		return
	var before: Array = _scrolls.get(mate.seat, [])
	var now: Array[Scroll] = []
	var safe: Array[Island] = []
	@warning_ignore("integer_division")
	for i in rows.size() / length:
		var row := rows.slice(i * length, (i + 1) * length)
		var number := int(row[Row.ISLAND])
		if number < 0 or number >= _world.islands.size():
			continue
		var scroll := Scroll.new()
		scroll.island = _world.islands[number].display_name
		scroll.spot = Vector3(row[Row.X], row[Row.Y], row[Row.Z])
		scroll.level = clampi(int(row[Row.LEVEL]), 1, Threat.HIGHEST)
		for old: Scroll in before: # keep the ones you know, or their Xs would be drawn again
			if old.island == scroll.island and old.spot.is_equal_approx(scroll.spot):
				scroll = old
		now.append(scroll)
		if row[Row.IS_SAFE] > 0.5:
			safe.append(_world.islands[number])
	_scrolls[mate.seat] = now
	_discoveries.mark(mate.seat, now)
	for island in safe:
		_discoveries.treasure_on(island, mate.seat).is_safe = true


# --- Digging --------------------------------------------------------------------------

func _on_dug(treasure: Treasure, progress: float) -> void:
	if Party.together and (progress == 0.0 or absf(progress - _told) > BIT):
		_told = progress
		_digs.rpc(number_of(treasure), progress)


@rpc("any_peer", "call_remote", "reliable")
func _digs(number: int, progress: float) -> void:
	var treasure := treasure_of(number)
	if treasure and is_finite(progress):
		treasure.dig(clampf(progress, 0.0, 1.0))


@rpc("any_peer", "call_remote", "reliable")
func _opened(number: int) -> void:
	var treasure := treasure_of(number)
	if treasure:
		treasure.open()
