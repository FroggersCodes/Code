class_name SharedTrip
extends Node
## Lets friends follow you into the mountain, and you them. Whoever opens an iron door with their scroll leads the
## trip. Everyone else digs out the same dungeon from the same number, and then the leader's computer tells them
## what happens in there. There's never more than one trip at a time.

signal opened(mate: Mate) # a friend's got an iron door open
signal called_off(reason: String) # they've left the mountain, so it shuts

const TICK := 0.5 # seconds between telling everyone what time it is
const LONGEST := 60 # letters in the panel at the top

## The friend who's leading a trip, or null if it's you or nobody.
var leader: Mate
var is_yours := false
## Whoever's leading has gone in.
var is_inside := false
var number := 0
var delve: Delve
## How much gold is left in there, from 0 to 1.
var left_over := 1.0

var _party: Party
var _dungeon: Dungeon
var _looks_like := 0 # the fingerprint of the leader's dungeon
var _followers: Array[int] = [] # friends who are in there with you, if you're leading
var _panels: Dictionary[int, Array] = {} # what you last told them about each fight
var _next_tick := 0.0


func set_up(party: Party, dungeon: Dungeon) -> void:
	_party = party
	_dungeon = dungeon
	dungeon.party = party
	dungeon.happened.connect(func(event: Vector3i) -> void: _tell_followers(_told, [event]))
	dungeon.asked.connect(func(event: Vector3i) -> void:
		if leader:
			_did.rpc_id(leader.id, event))
	dungeon.chipped.connect(func(room: int, thing: int, amount: float, where: Vector3) -> void:
		for id in others_inside():
			_chip.rpc_id(id, room, thing, amount, where))


func is_on() -> bool:
	return is_yours or leader != null


## The seat of whoever's leading, or -1.
func leaders_seat() -> int:
	return _party.seat if is_yours else leader.seat if leader else -1


## Everybody else who's in there. Only the leader knows for sure.
func others_inside() -> Array[int]:
	if is_yours:
		return _followers
	var ids: Array[int] = []
	for mate in _dungeon.company():
		ids.append(mate.id)
	return ids


## False if a step there could end in the lava. Nobody gets bumped off a stone, or over the edge.
func is_safe_step(step: Vector3) -> bool:
	var room := _dungeon.here as Room if _dungeon.is_on else null
	if not room or not room.plan.has_lava():
		return true
	var feet := _dungeon.player.global_position
	return room.can_stand(feet) and room.can_stand(feet + step)


## True if the dungeon you've dug out is the one they're in.
func is_the_same() -> bool:
	return _dungeon.number == number and _dungeon.fingerprint() == _looks_like


# --- Your own trip --------------------------------------------------------------------

## You've opened an iron door. The dungeon has to be prepared already.
func open(which: Delve, with_number: int) -> void:
	leader = null
	is_yours = true
	is_inside = false
	delve = which
	number = with_number
	left_over = _dungeon.left_over
	_looks_like = _dungeon.fingerprint()
	tell()


## The door's shut again, or you've come out. That ends it for everyone.
func close() -> void:
	if is_yours:
		_forget_it()
		if Party.together:
			_shut.rpc()


## You're in, whoever's trip it is.
func go_in() -> void:
	if is_yours:
		is_inside = true
		tell()
	elif leader:
		_came_in.rpc_id(leader.id)


## You're out again.
func come_out() -> void:
	if is_yours:
		close()
	elif leader:
		_went_out.rpc_id(leader.id)


## Tells one friend, or all of them, about the trip you're leading.
func tell(id := 0) -> void:
	if not is_yours:
		return
	var about := [_party.delves.find(delve), number, _looks_like, is_inside, left_over]
	if id != 0:
		_leads.rpc_id.callv([id] + about)
	elif Party.together:
		_leads.rpc.callv(about)


## Called on every beat.
func tell_followers() -> void:
	if not is_yours or _followers.is_empty() or not _dungeon.is_on:
		return
	for room in _dungeon.rooms:
		var fight := room as FightRoom
		if fight and fight.stage == FightRoom.Stage.FIGHTING:
			var panel := [fight.struggle, snappedf(fight.boss_left, 0.005)]
			if panel != _panels.get(room.plan.index):
				_panels[room.plan.index] = panel
				_tell_followers(_panel, [room.plan.index] + panel)
	_next_tick -= Party.BEAT
	if _next_tick <= 0.0:
		_next_tick = TICK
		for id in _followers:
			_clock_is.rpc_id(id, _dungeon.clock)


func _tell_followers(what: Callable, about: Array) -> void:
	for id in _followers:
		what.rpc_id.callv([id] + about)


func forget(mate: Mate) -> void:
	_followers.erase(mate.id)
	if mate == leader:
		_forget_it()
		called_off.emit("%s has gone home, and %s shuts." % [mate.called, delve.door])


func _forget_it() -> void:
	leader = null
	is_yours = false
	is_inside = false
	_followers.clear()
	_panels.clear()


# --- Hearing about a friend's ---------------------------------------------------------

func _sender() -> Mate:
	return _party.mate_of(multiplayer.get_remote_sender_id())


## If two of you open a door at the same moment, it's the trip of whoever went in first, or else of whoever joined
## the game first.
@rpc("any_peer", "call_remote", "reliable")
func _leads(which: int, with_number: int, looks_like: int, inside: bool, gold_left: float) -> void:
	var mate := _sender()
	if not mate or which < 0 or which >= _party.delves.size() or not is_finite(gold_left):
		return
	if is_on() and mate != leader:
		if is_inside and not inside or is_inside == inside and leaders_seat() < mate.seat:
			return
		_forget_it()
		called_off.emit("%s opened %s just before you did." % [mate.called, _party.delves[which].door])
	var is_news := leader == null
	leader = mate
	delve = _party.delves[which]
	number = with_number
	left_over = clampf(gold_left, 0.0, 1.0)
	_looks_like = looks_like
	is_inside = inside
	if is_news:
		opened.emit(mate)


@rpc("any_peer", "call_remote", "reliable")
func _shut() -> void:
	var mate := _sender()
	if mate and mate == leader:
		_forget_it()
		called_off.emit("%s has come out, and %s shuts behind you." % [mate.called, delve.door])


# --- Friends coming in and going out --------------------------------------------------

## A friend's come in after you, so they need to know about everything they've missed.
@rpc("any_peer", "call_remote", "reliable")
func _came_in() -> void:
	var mate := _sender()
	if not mate or not is_yours or not _dungeon.is_on:
		return
	var numbers := PackedInt32Array()
	for event in _dungeon.story:
		numbers.append_array([event.x, event.y, event.z])
	_so_far.rpc_id(mate.id, _dungeon.clock, numbers, _dungeon.sum_up(), _dungeon.whats_charted())
	if mate.id not in _followers:
		_followers.append(mate.id)
	_panels.clear()
	_party.fights.catch_up_below(mate.id)


@rpc("any_peer", "call_remote", "reliable")
func _went_out() -> void:
	var mate := _sender()
	if mate:
		_followers.erase(mate.id)


@rpc("any_peer", "call_remote", "reliable")
func _so_far(clock: float, numbers: PackedInt32Array, sums: PackedInt32Array, charted: PackedByteArray) -> void:
	if not _is_from_leader() or not is_finite(clock) or numbers.size() % 3 != 0:
		return
	var story: Array[Vector3i] = []
	for i in range(0, numbers.size(), 3):
		story.append(Vector3i(numbers[i], numbers[i + 1], numbers[i + 2]))
	_dungeon.catch_up(clock, story, sums, charted)


## True if you're in the dungeon of whoever has just sent something.
func _is_from_leader() -> bool:
	return leader != null and _sender() == leader and _dungeon.is_on and not _dungeon.is_led_by_you


# --- What happens in there ------------------------------------------------------------

## A friend's opened a chest or rung a bell. If that's possible, everybody gets to hear about it.
@rpc("any_peer", "call_remote", "reliable")
func _did(event: Vector3i) -> void:
	var mate := _sender()
	if mate and is_yours and mate.id in _followers and event.y < Dungeon.DEEDS:
		_dungeon.happen(event)


@rpc("any_peer", "call_remote", "reliable")
func _told(event: Vector3i) -> void:
	if _is_from_leader():
		_dungeon.hear(event)


@rpc("any_peer", "call_remote", "reliable")
func _chip(room: int, thing: int, amount: float, where: Vector3) -> void:
	if _sender() and is_finite(amount) and where.is_finite():
		_dungeon.chip(room, thing, maxf(amount, 0.0), where)


@rpc("any_peer", "call_remote", "reliable")
func _panel(room: int, text: String, boss_left: float) -> void:
	if _is_from_leader() and room >= 0 and room < _dungeon.rooms.size() and is_finite(boss_left):
		var fight := _dungeon.rooms[room] as FightRoom
		if fight:
			fight.struggle = text.left(LONGEST)
			fight.boss_left = boss_left


@rpc("any_peer", "call_remote", "unreliable")
func _clock_is(seconds: float) -> void:
	if _is_from_leader() and is_finite(seconds):
		_dungeon.set_clock(seconds)
