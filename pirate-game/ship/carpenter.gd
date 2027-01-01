class_name Carpenter
extends Node
## Mending your ship. The hull gets a hole in it for every PLANK it loses, and you can nail those shut and sew up the
## sails yourself. With a crew, press R and one of them does it, until there's nothing left to mend or nothing left to
## mend it with.

signal began
signal finished(report: String)

const PLANK := 12.0 # hull for each piece of wood
const PLANK_SECONDS := 3.0
const PATCH_SECONDS := 4.0 # to close one hole in the sails
const HANDY := 1.7 # how much faster it goes with somebody who knows how
const PATIENCE := 5.0 # seconds. If they still can't get to a hole by then, never mind
const CRUMB := 0.001 # adding up small steps never comes out exact, so ignore anything smaller

var is_busy := false

var _ship: Ship
var _captain: Captain
var _plank := 0.0 # how much hull the wood they're nailing on has left to give
var _walking := 0.0 # how long they've been on their way to the next hole
var _patch := 0.0 # how much of a hole the cloth they're sewing on has left to close


func set_up(ship: Ship, captain: Captain) -> void:
	_ship = ship
	_captain = captain


## Gets them started, or tells them to stop.
func ask() -> void:
	if is_busy:
		stop()
	elif can_mend():
		is_busy = true
		began.emit()
	else:
		finished.emit(_report())


func update(delta: float) -> void:
	_break_planks()
	if is_busy and _ship.mates.is_empty():
		stop()
	if _ship.has_knack(Shipmate.Knack.TOOLS):
		delta *= HANDY
	_ship.is_mending = is_busy
	_ship.could_mend = is_needed() and can_mend()
	if not is_busy:
		return
	# One of them hammers while another one sews. They have to get to the hole first.
	_walking = 0.0 if _ship.is_mender_there() else _walking + delta
	var is_on_the_way := _walking > 0.0 and _walking < PATIENCE and _hull_is_hurt() and _plank + _captain.supplies[Captain.WOOD] > 0.0
	var is_nailing := is_on_the_way or _mend_hull(delta)
	var is_sewing := _mend_sails(delta)
	_ship.put_to_work(is_nailing)
	if not is_nailing and not is_sewing:
		stop()
		finished.emit(_report())


func stop() -> void:
	is_busy = false
	_ship.is_mending = false
	_ship.put_to_work(false)


## Keeps the number of holes in the deck right. New ones turn up anywhere.
func _break_planks() -> void:
	if _ship.hull <= 0.0:
		return
	var wanted := mini(ceili((_ship.max_hull() - _ship.hull) / PLANK - 0.05), Breaches.PLACES)
	var broken := _ship.breached
	while Breaches.count(broken) < wanted:
		broken |= 1 << randi() % Breaches.PLACES
	for i in Breaches.PLACES:
		if Breaches.count(broken) > wanted:
			broken &= ~(1 << i)
	if broken != _ship.breached:
		_ship.breached = broken


## Somebody has nailed a plank over one of the holes. Returns false if there's no wood.
func nail(place: int) -> bool:
	if place < 0 or place >= Breaches.PLACES or _ship.breached & 1 << place == 0:
		return true # somebody else was quicker
	if _captain.use(Captain.WOOD) == 0:
		return false
	_ship.breached &= ~(1 << place)
	_ship.hull = minf(_ship.hull + PLANK, _ship.max_hull())
	return true


## Somebody has sewn up a hole in the sails.
func sew() -> bool:
	if _ship.torn <= 0.0:
		return true
	if _captain.use(Captain.SAILCLOTH) == 0:
		return false
	_ship.torn = maxf(_ship.torn - 1.0, 0.0)
	return true


## True if something's broken and you have what it takes to mend it.
func can_mend() -> bool:
	return _hull_is_hurt() and _plank + _captain.supplies[Captain.WOOD] > 0.0 or _ship.torn > 0.0 and _patch + _captain.supplies[Captain.SAILCLOTH] > 0.0


## True if it's bad enough to tell you about.
func is_needed() -> bool:
	return _ship.hull < _ship.max_hull() * 0.85 or _ship.torn >= 1.0


func _hull_is_hurt() -> bool:
	return _ship.hull < _ship.max_hull()


## Returns false if there's nothing to do, or nothing to do it with.
func _mend_hull(delta: float) -> bool:
	if not _hull_is_hurt():
		return false
	if _plank <= 0.0:
		_plank = PLANK * _captain.use(Captain.WOOD)
	var mended := minf(minf(PLANK / PLANK_SECONDS * delta, _plank), _ship.max_hull() - _ship.hull)
	_ship.hull += mended
	_plank = _without_crumbs(_plank - mended)
	if _ship.max_hull() - _ship.hull < CRUMB:
		_ship.hull = _ship.max_hull()
	return mended > 0.0


func _mend_sails(delta: float) -> bool:
	if _ship.torn <= 0.0:
		return false
	if _patch <= 0.0:
		_patch = _captain.use(Captain.SAILCLOTH)
	var mended := minf(minf(delta / PATCH_SECONDS, _patch), _ship.torn)
	_ship.torn = _without_crumbs(_ship.torn - mended)
	_patch = _without_crumbs(_patch - mended)
	return mended > 0.0


func _without_crumbs(amount: float) -> float:
	return amount if amount > CRUMB else 0.0


## What they say when they've stopped, or why they can't start.
func _report() -> String:
	var needs := PackedStringArray()
	if _hull_is_hurt():
		needs.append("wood for the hull")
	if _ship.torn > 0.0:
		needs.append("cloth for the sails")
	return "\"She's good as new, captain!\"" if needs.is_empty() else "\"We need %s, captain.\"" % " and ".join(needs)
