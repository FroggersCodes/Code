class_name SharedLoads
extends Node
## There's only one of every chest, idol and crate, and everybody sees it in the same place. Whoever finds something
## tells the others, and when two of you reach for the same thing, the host decides who gets it. Everyone can see
## what's on everyone's shelves as well.

signal moved(burden: Burden) # a friend has put something down
signal handed_over(by: Mate, prize: Prize) # a friend's put something on your shelves
signal paid(by: Mate, gold: int, what: String) # a friend's sold something that you found together

## The numbers in a row about a burden. CARRIER is the seat of whoever's holding it, or -1. DECK is 0 when it isn't on a
## ship, or 1 more than the seat of whoever owns the ship. LATER is how many seconds it takes to appear.
enum Row { GOOD, WORTH, COUNT, IS_SHARED, CARRIER, DECK, X, Y, Z, TURN_X, TURN_Y, TURN_Z, TURN_W, IS_AFLOAT, IS_LOST, LATER }

const ASK_AGAIN := 0.6 # seconds
const CROWDED := 200 # nobody's got this many things lying about
const MOST_GOLD := 5000 # for one thing
const MOST_ON_SHELVES := 60
const TOGETHER := 0.3 # seconds. Things that get sold this soon after each other are one piece of news.

var _party: Party
var _porter: Porter
var _captain: Captain
var _asked_at: Dictionary[int, float] = {}
var _offered := -1 # what you're trying to put on a friend's shelves
var _told := PackedInt32Array() # what you last said was on yours
var _sales := 0 # what a friend's been selling in the last moment
var _sold_for := 0


func set_up(party: Party, porter: Porter, captain: Captain) -> void:
	_party = party
	_porter = porter
	_captain = captain
	porter.appeared.connect(_announce)
	porter.set_down.connect(_announce)
	porter.asked.connect(_ask)
	porter.gone.connect(func(burden: Burden) -> void:
		if Party.together:
			_gone.rpc(burden.id))


# --- Friends coming and going ---------------------------------------------------------

## Tells somebody who has just joined what's on your shelves, and the host tells them about everything that's lying
## about.
func tell(id: int) -> void:
	_shelves_are.rpc_id(id, _list_shelves())
	if _party.state == Party.State.HOSTING:
		for burden in _porter.burdens:
			_there_is.rpc_id(id, burden.id, _describe(burden))


## They take what they're holding with them, and whatever's on their deck.
func forget(mate: Mate) -> void:
	for burden: Burden in _porter.burdens.duplicate():
		if burden.carrier == mate.seat or burden.vessel == mate.ship:
			_porter.remove(burden)


## You're going to somebody else's sea. Everything you left lying about comes along on your shelves.
func hand_over() -> void:
	_porter.pack_up()
	_told.clear()


## You're on your own again, and what's lying about is theirs.
func take_over() -> void:
	_asked_at.clear()
	_offered = -1
	_told.clear()
	_porter.start_over()


# --- Turning things into numbers ------------------------------------------------------

func _describe(burden: Burden) -> PackedFloat32Array:
	var row := PackedFloat32Array()
	row.resize(Row.size())
	var turn := burden.at.basis.orthonormalized().get_rotation_quaternion()
	row[Row.GOOD] = Wares.ALL.find(burden.prize.good)
	row[Row.WORTH] = burden.prize.worth
	row[Row.COUNT] = burden.prize.count
	row[Row.IS_SHARED] = float(burden.prize.is_shared)
	row[Row.CARRIER] = burden.carrier
	row[Row.DECK] = _party.seat_of(burden.vessel) + 1 if burden.vessel else 0
	row[Row.X] = burden.at.origin.x
	row[Row.Y] = burden.at.origin.y
	row[Row.Z] = burden.at.origin.z
	row[Row.TURN_X] = turn.x
	row[Row.TURN_Y] = turn.y
	row[Row.TURN_Z] = turn.z
	row[Row.TURN_W] = turn.w
	row[Row.IS_AFLOAT] = float(burden.is_afloat)
	row[Row.IS_LOST] = float(burden.is_lost)
	row[Row.LATER] = burden.later
	return row


func _sender() -> Mate:
	return _party.mate_of(multiplayer.get_remote_sender_id())


# --- Where everything is --------------------------------------------------------------

func _announce(burden: Burden) -> void:
	if Party.together:
		_there_is.rpc(burden.id, _describe(burden))


## Something new, or something that's been put down.
@rpc("any_peer", "call_remote", "reliable")
func _there_is(number: int, row: PackedFloat32Array) -> void:
	var mate := _sender()
	if not mate or not Track.makes_sense(row, Row.size()):
		return
	var good := int(row[Row.GOOD])
	var carrier := int(row[Row.CARRIER])
	var deck := int(row[Row.DECK]) - 1
	var vessel := _party.ship_in(deck) if deck >= 0 else null
	if good < 0 or good >= Wares.ALL.size() or deck >= 0 and not vessel:
		return
	var burden := _porter.find(number)
	var is_new := burden == null
	if is_new:
		if _porter.burdens.size() >= CROWDED:
			return
		var prize := Prize.make(Wares.ALL[good], clampi(int(row[Row.WORTH]), 0, MOST_GOLD), clampi(int(row[Row.COUNT]), 1, 99))
		prize.is_shared = row[Row.IS_SHARED] > 0.5
		burden = _porter.add(prize, number)
	elif burden.carrier != mate.seat and not (burden.carrier == Burden.NOBODY and burden.vessel == mate.ship):
		return # only whoever's holding it can put it down, or the sea when their ship goes under
	if carrier != Burden.NOBODY:
		_give(burden, carrier)
		return
	var turn := Quaternion(row[Row.TURN_X], row[Row.TURN_Y], row[Row.TURN_Z], row[Row.TURN_W])
	var basis := Basis(turn.normalized()) if turn.length() > 0.5 else Basis.IDENTITY
	burden.lie(Transform3D(basis, Vector3(row[Row.X], row[Row.Y], row[Row.Z])), vessel, row[Row.IS_AFLOAT] > 0.5)
	burden.is_lost = row[Row.IS_LOST] > 0.5
	burden.show()
	if row[Row.LATER] > 0.0 and is_new:
		burden.wait(minf(row[Row.LATER], 10.0))
	if not is_new:
		moved.emit(burden)
	if vessel and deck == _party.seat:
		_porter.changed.emit() # it's on your deck, so it's yours if they leave


# --- Picking things up ----------------------------------------------------------------

func _ask(burden: Burden) -> void:
	if _party.runs_the_sea():
		_decide(burden.id, _party.seat)
	elif Track.clock() - _asked_at.get(burden.id, -INF) > ASK_AGAIN:
		_asked_at[burden.id] = Track.clock()
		_asks.rpc_id(Party.HOST, burden.id)


@rpc("any_peer", "call_remote", "reliable")
func _asks(number: int) -> void:
	var mate := _sender()
	if mate and _party.runs_the_sea():
		_decide(number, mate.seat)


## Whoever asks first gets it. Only the host does this.
func _decide(number: int, seat: int) -> void:
	var burden := _porter.find(number)
	if burden and burden.carrier == Burden.NOBODY:
		_has.rpc(number, seat)
		_give(burden, seat)


@rpc("authority", "call_remote", "reliable")
func _has(number: int, seat: int) -> void:
	var burden := _porter.find(number)
	if burden:
		_give(burden, seat)


func _give(burden: Burden, seat: int) -> void:
	_asked_at.erase(burden.id)
	if seat == _party.seat:
		_porter.lift(burden)
	elif burden != _porter.yours:
		burden.go_with(seat)
		burden.hide()


## It's been sold, or it's on somebody's shelves.
@rpc("any_peer", "call_remote", "reliable")
func _gone(number: int) -> void:
	var burden := _porter.find(number)
	if not burden or not _sender():
		return
	if burden != _porter.yours:
		_porter.remove(burden)
	elif number == _offered:
		_offered = -1
		_porter.let_go(true)
		moved.emit(burden)


# --- Shelves --------------------------------------------------------------------------

func _list_shelves() -> PackedInt32Array:
	var list := PackedInt32Array()
	for prize in _captain.shelves:
		list.append_array([Wares.ALL.find(prize.good), prize.count])
	for totem in _captain.totems:
		list.append_array([Wares.ALL.find(totem), 1])
	return list


## Call this when there's something else on your shelves, or on the railing.
func tell_shelves() -> void:
	var list := _list_shelves()
	if Party.together and list != _told:
		_told = list
		_shelves_are.rpc(list)


@rpc("any_peer", "call_remote", "reliable")
func _shelves_are(list: PackedInt32Array) -> void:
	var mate := _sender()
	if not mate or list.size() % 2 != 0 or list.size() > MOST_ON_SHELVES * 2:
		return
	var prizes: Array[Prize] = []
	var totems: Array[Good] = []
	for i in range(0, list.size(), 2):
		if list[i] < 0 or list[i] >= Wares.ALL.size():
			continue
		if Totems.is_one(Wares.ALL[list[i]]):
			totems.append(Wares.ALL[list[i]])
		else:
			prizes.append(Prize.make(Wares.ALL[list[i]], -1, clampi(list[i + 1], 1, Prize.IN_A_DISH)))
	mate.ship.treasure = prizes
	mate.ship.totems = totems


## Puts what's in your arms on a friend's shelves, or in their hold. It's up to their computer whether it fits.
func offer(mate: Mate) -> void:
	var burden := _porter.yours
	if burden and Track.clock() - _asked_at.get(burden.id, -INF) > ASK_AGAIN:
		_asked_at[burden.id] = Track.clock()
		_offered = burden.id
		_offers.rpc_id(mate.id, burden.id)


@rpc("any_peer", "call_remote", "reliable")
func _offers(number: int) -> void:
	var mate := _sender()
	var burden := _porter.find(number)
	if not mate or not burden or burden.carrier != mate.seat:
		return
	var prize := burden.prize.duplicate() as Prize
	if not _porter.store(burden.prize):
		_no_room.rpc_id(mate.id)
		return
	_gone.rpc(number)
	_porter.remove(burden)
	handed_over.emit(mate, prize)
	_porter.changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _no_room() -> void:
	var mate := _sender()
	if mate and _offered >= 0:
		_offered = -1
		_porter.refuse("%s has already got one of those." % mate.called if _porter.yours and Totems.is_one(_porter.yours.prize.good) else "There's no room for it on %s's ship." % mate.called)


# --- Sharing the gold -----------------------------------------------------------------

## You've sold something. If you found it together, everybody gets the same for it as you do.
func share_out(prize: Prize, gold: int) -> void:
	if prize.is_shared and Party.together:
		_sold.rpc(Wares.ALL.find(prize.good), prize.count, gold)


@rpc("any_peer", "call_remote", "reliable")
func _sold(good: int, count: int, gold: int) -> void:
	var mate := _sender()
	if not mate or good < 0 or good >= Wares.ALL.size() or gold <= 0:
		return
	_sales += 1
	_sold_for += mini(gold, MOST_GOLD * maxi(count, 1))
	_captain.gold += mini(gold, MOST_GOLD * maxi(count, 1))
	if _sales > 1:
		return # the first one tells you about all of them
	var what := "the " + Prize.make(Wares.ALL[good], -1, clampi(count, 1, 99)).describe()
	var seat := mate.seat
	await get_tree().create_timer(TOGETHER).timeout
	var all := _sold_for
	var how_many := _sales
	_sales = 0
	_sold_for = 0
	if _party.mate_in(seat):
		paid.emit(_party.mate_in(seat), all, what if how_many == 1 else "what you found together")
