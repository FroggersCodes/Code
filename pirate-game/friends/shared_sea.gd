class_name SharedSea
extends Node
## Makes sure you and your friends sail the same sea. The host's computer runs the skeletons, the
## merchants and the weather, and the others follow along. Cannonballs fly on everybody's screen, but
## only one computer decides what each of them hits.

signal wreck_emptied(wreck: SunkenWreck, by_you: bool) # somebody's got the drowned chest

const SKELETONS := 10 # ships go by numbers: 0 to 3 are captains', and these are where the others start
const MERCHANTS := 20
const NOBODY := -1
const BEATS := 2 # news about ships goes out every second time
const SKY_EVERY := 1.0 # seconds
const SLEEPY := 2.0 # seconds it takes everyone to agree on the time after somebody's slept

## What comes after Ship.NEWS in a row. DOING is 0 when it isn't there, or 1 more than its mood. AFTER is
## the ship it's chasing, or being chased by. THIRD is the merchant a skeleton went for, or whether a
## merchant's at anchor.
enum Extra { DOING, AFTER, THIRD }

var _party: Party
var _skeletons: SkeletonFleet
var _merchants: Merchants
var _battle: Battle
var _flotsam: Flotsam
var _weather: Weather
var _ocean: Ocean
var _drowned: DrownedShips
var _tracks: Dictionary[int, Track] = {}
const MOST_WRECKS := 6

var _met: Dictionary[int, bool] = {} # the ships you've heard about since you joined
var _knows_sky := false
var _slept_at := -INF
var _beat := 0
var _next_sky := 0.0


func set_up(party: Party, skeletons: SkeletonFleet, merchants: Merchants, battle: Battle, flotsam: Flotsam, weather: Weather, ocean: Ocean, drowned: DrownedShips) -> void:
	_party = party
	_skeletons = skeletons
	_merchants = merchants
	_battle = battle
	_flotsam = flotsam
	_weather = weather
	_ocean = ocean
	_drowned = drowned
	drowned.rose.connect(func(wreck: SunkenWreck) -> void:
		if _party.state == Party.State.HOSTING:
			_rose.rpc(wreck.number, wreck.position, wreck.heading, wreck.age, false))
	battle.decides = _decides
	battle.launched.connect(_on_launched)
	flotsam.stocked.connect(_on_stocked)
	for ship in _all():
		ship.copy_hurt.connect(func(amount: float, by: Ship) -> void: _hurt.rpc_id(Party.HOST, number_of(ship), amount, number_of(by)))
		ship.copy_torn.connect(func(by: Ship) -> void: _tear.rpc_id(Party.HOST, number_of(ship), number_of(by)))


# --- Whose ship is whose --------------------------------------------------------------

func number_of(ship: Ship) -> int:
	if ship is SkeletonShip:
		return SKELETONS + _skeletons.everyone().find(ship)
	if ship is MerchantShip:
		return MERCHANTS + _merchants.everyone().find(ship)
	return _party.seat_of(ship) if ship else NOBODY


func ship_of(number: int) -> Ship:
	if number >= 0 and number < Party.MOST:
		return _party.ship_in(number)
	var list: Array[Ship] = []
	list.append_array(_merchants.everyone() if number >= MERCHANTS else _skeletons.everyone())
	var i := number - (MERCHANTS if number >= MERCHANTS else SKELETONS)
	return list[i] if i >= 0 and i < list.size() else null


## Every ship that isn't a captain's.
func _all() -> Array[Ship]:
	var list: Array[Ship] = []
	list.append_array(_skeletons.everyone())
	list.append_array(_merchants.everyone())
	return list


# --- Who runs it ----------------------------------------------------------------------

## The host runs everything from now on.
func hand_over() -> void:
	_battle.clear()
	_flotsam.clear()
	_drowned.clear()
	_drowned.is_up_to_you = false
	_knows_sky = false
	_tracks.clear()
	_met.clear()
	for ship in _all():
		ship.is_copy = true


## You're alone again, so it all carries on from where it is.
func take_over() -> void:
	_tracks.clear()
	_drowned.is_up_to_you = true
	for ship in _all():
		ship.is_copy = false


## A friend's ship is about to disappear, so nobody should be thinking about it any more.
func forget(lost: Ship) -> void:
	for ship: SkeletonShip in _skeletons.everyone():
		if ship.prey == lost:
			ship.prey = null
		ship.hit_by.erase(lost)
	for ship: MerchantShip in _merchants.everyone():
		ship.hit_by.erase(lost)
	_battle.forget(lost)


## Tells someone who has just joined what they've missed.
func catch_up(id: int) -> void:
	_tell_sky(id)
	for wreck in _drowned.wrecks:
		_rose.rpc_id(id, wreck.number, wreck.position, wreck.heading, wreck.age, wreck.is_emptied)
	for item in _flotsam.loot:
		if item.id != "" and _flotsam.kind_of(item) >= 0:
			_float.rpc_id(id, item.id, _flotsam.kind_of(item), Vector2(item.position.x, item.position.z))


## Called on every beat, but only by the host.
func tell() -> void:
	_beat += 1
	if _beat % BEATS == 0:
		var rows := PackedFloat32Array()
		for ship: SkeletonShip in _skeletons.everyone():
			rows.append_array(ship.tell())
			rows.append_array([ship.mood + 1 if ship.visible else 0, number_of(ship.prey if ship.mood == SkeletonShip.Mood.HUNT else null), number_of(ship.victim)])
		for ship: MerchantShip in _merchants.everyone():
			rows.append_array(ship.tell())
			rows.append_array([0 if not ship.visible else 1, number_of(ship.hunter), float(ship.anchored)])
		_ships_are.rpc(Track.clock(), rows)
	_next_sky -= Party.BEAT
	if _next_sky <= 0.0:
		_next_sky = SKY_EVERY
		_tell_sky()


@rpc("authority", "call_remote", "unreliable")
func _ships_are(stamp: float, rows: PackedFloat32Array) -> void:
	var length := Ship.NEWS.size() + Extra.size()
	var skeletons := _skeletons.everyone().size()
	if not is_finite(stamp) or not Track.makes_sense(rows, length * (skeletons + _merchants.everyone().size())):
		return
	for i in rows.size() / length:
		var number := SKELETONS + i if i < skeletons else MERCHANTS + i - skeletons
		if not _tracks.has(number):
			var kinds: Array[Track.Kind] = []
			kinds.assign(Ship.NEWS + [Track.Kind.STEPS, Track.Kind.STEPS, Track.Kind.STEPS])
			_tracks[number] = Track.new(kinds)
		_tracks[number].hear(stamp, rows.slice(i * length, (i + 1) * length))


## Puts the skeletons and merchants where the host says they are.
func move_ships() -> void:
	for number in _tracks:
		var row := _tracks[number].now()
		if row.is_empty():
			continue
		var first := Ship.NEWS.size()
		var ship := ship_of(number)
		var is_news := number not in _met
		_met[number] = true
		ship.copy(row)
		var after := ship_of(int(row[first + Extra.AFTER]))
		if ship is SkeletonShip:
			ship.victim = ship_of(int(row[first + Extra.THIRD])) as MerchantShip
			_skeletons.follow(ship, int(row[first + Extra.DOING]) - 1, after, _flotsam, is_news)
		elif ship is MerchantShip:
			ship.anchored = row[first + Extra.THIRD] > 0.5
			_merchants.follow(ship, after, is_news)


# --- The sky and the waves ------------------------------------------------------------

func _tell_sky(id := 0) -> void:
	if id == 0:
		_sky_is.rpc(_ocean.time, _weather.tell())
	else:
		_sky_is.rpc_id(id, _ocean.time, _weather.tell())


@rpc("authority", "call_remote", "reliable")
func _sky_is(waves: float, sky: PackedFloat64Array) -> void:
	if not is_finite(waves) or sky.size() != Weather.NEWS:
		return
	if Track.clock() - _slept_at < SLEEPY: # the host might not have heard yet
		sky[0] = _weather.hour
	var off := waves - _ocean.time
	_ocean.time += off if absf(off) > 1.0 or not _knows_sky else off * 0.1 # small corrections, so the sea doesn't jump
	_weather.hear(sky, not _knows_sky)
	_knows_sky = true


## Somebody rested at an inn, so it's later for everyone.
func sleep_until(hour: float) -> void:
	_weather.hour = hour
	if Party.together:
		_slept_at = Track.clock()
		_slept.rpc(hour)


@rpc("any_peer", "call_remote", "reliable")
func _slept(hour: float) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	if mate and is_finite(hour):
		_weather.hour = fposmod(hour, 24.0)
		_slept_at = Track.clock()
		_party.heard.emit("%s slept until %s." % [mate.called, "morning" if _weather.hour < 12.0 else "nightfall"])


# --- Cannonballs ----------------------------------------------------------------------

## If you fired it, your computer decides what it hits. If a skeleton or a merchant did, whoever runs
## the ship it hits decides. You can't sink a friend.
func _decides(shooter: Ship, target: Ship) -> bool:
	if _party.seat_of(shooter) >= 0:
		return not shooter.is_copy and _party.seat_of(target) < 0
	return not target.is_copy


func _on_launched(ship: Ship, muzzle: Vector3, velocity: Vector3, damage: float) -> void:
	if Party.together:
		_ball.rpc(number_of(ship), muzzle, velocity, damage)


@rpc("any_peer", "call_remote", "reliable")
func _ball(number: int, muzzle: Vector3, velocity: Vector3, damage: float) -> void:
	var ship := ship_of(number)
	if ship and ship.is_copy and muzzle.is_finite() and velocity.is_finite() and _speaks_for(number):
		_battle.launch(ship, muzzle, velocity, damage)


@rpc("any_peer", "call_remote", "reliable")
func _hurt(number: int, amount: float, by: int) -> void:
	var ship := ship_of(number)
	if ship and not ship.is_copy and is_finite(amount) and amount > 0.0:
		ship.hurt(minf(amount, 60.0), ship_of(by))


@rpc("any_peer", "call_remote", "reliable")
func _tear(number: int, by: int) -> void:
	var ship := ship_of(number)
	if ship and not ship.is_copy:
		ship.tear(ship_of(by))


## True if whoever just sent this looks after that ship.
func _speaks_for(number: int) -> bool:
	var id := multiplayer.get_remote_sender_id()
	if number >= SKELETONS:
		return id == Party.HOST
	var mate := _party.mate_of(id)
	return mate != null and mate.seat == number


# --- Ships that come back up ----------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rose(number: int, where: Vector3, heading: float, age: float, is_emptied: bool) -> void:
	if not where.is_finite() or not is_finite(heading) or not is_finite(age) or _drowned.find(number):
		return
	var wreck := _drowned.rise(number, where, heading, clampf(age, 0.0, SunkenWreck.RISING + SunkenWreck.STAYS + SunkenWreck.SINKING))
	if is_emptied:
		wreck.empty()


## Your doorman's found a drowned captain, and the host has to bring their ship up.
func raise_wreck(where: Vector3) -> void:
	if _party.runs_the_sea():
		_drowned.raise_at(where)
	else:
		_found.rpc_id(Party.HOST, where)


@rpc("any_peer", "call_remote", "reliable")
func _found(where: Vector3) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	if mate and _party.runs_the_sea() and where.is_finite() and _drowned.wrecks.size() < MOST_WRECKS and mate.ship.distance_to(where) < 200.0:
		_drowned.raise_at(where * Vector3(1, 0, 1))


## You want the chest. There's only one, so the host decides.
func empty_wreck(wreck: SunkenWreck) -> void:
	if _party.runs_the_sea():
		_let_have(wreck, _party.seat)
	else:
		_wants.rpc_id(Party.HOST, wreck.number)


@rpc("any_peer", "call_remote", "reliable")
func _wants(number: int) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	var wreck := _drowned.find(number)
	if mate and wreck and _party.runs_the_sea():
		_let_have(wreck, mate.seat)


func _let_have(wreck: SunkenWreck, seat: int) -> void:
	if wreck.is_emptied:
		return
	if Party.together:
		_emptied.rpc(wreck.number, seat)
	wreck.empty()
	wreck_emptied.emit(wreck, seat == _party.seat)


@rpc("authority", "call_remote", "reliable")
func _emptied(number: int, seat: int) -> void:
	var wreck := _drowned.find(number)
	if wreck and not wreck.is_emptied:
		wreck.empty()
		wreck_emptied.emit(wreck, seat == _party.seat)


# --- Things that float ----------------------------------------------------------------

## Everyone sees the same things, and gets their own share of what's in them.
func _on_stocked(item: Loot) -> void:
	if Party.together:
		_float.rpc(item.id, _flotsam.kind_of(item), Vector2(item.position.x, item.position.z))


@rpc("any_peer", "call_remote", "reliable")
func _float(id: String, kind: int, where: Vector2) -> void:
	if where.is_finite() and id.length() < 40:
		_flotsam.copy(id, kind, Vector3(where.x, 0.0, where.y))
