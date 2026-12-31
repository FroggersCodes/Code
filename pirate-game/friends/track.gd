class_name Track
extends RefCounted
## The last second or so of what a friend's computer has told us about something, like where their
## ship is. News comes in bursts, so this shows it a moment late and glides from one piece to the
## next. Each piece of news is a row of numbers.

## What a number does between one piece of news and the next. JUMPS is a number that only changes when
## the thing has gone straight to somewhere else, so there's nothing to glide through. CLIMBS is how far
## through something they are: it glides up, but when it drops they've started something else.
enum Kind { GLIDES, TURNS, STEPS, JUMPS, CLIMBS }

const LATE := 0.12 # seconds
const GUESSES := 0.2 # how long it carries on the same way when the news stops coming
const KEEPS := 1.5
const DRIFT := 0.004 # how many seconds two clocks could drift apart in one

var _kinds: Array[Kind] = []
var _rows: Array[PackedFloat32Array] = []
var _times: Array[float] = [] # by their clock
var _gap := INF # what to add to their clock to get ours, counting how long news takes to get here
var _heard_at := 0.0


func _init(kinds: Array[Kind]) -> void:
	_kinds = kinds


## Seconds on this computer's own clock.
static func clock() -> float:
	return Time.get_ticks_usec() / 1000000.0


## True if a row that has just come in could be one of these.
static func makes_sense(row: PackedFloat32Array, size: int) -> bool:
	if row.size() != size:
		return false
	for number in row:
		if not is_finite(number):
			return false
	return true


## `stamp` is what their clock said when they sent it.
func hear(stamp: float, row: PackedFloat32Array) -> void:
	if row.size() != _kinds.size() or not _times.is_empty() and stamp <= _times[-1]:
		return # it was overtaken on the way
	var here := clock()
	_gap = minf(_gap + DRIFT * (here - _heard_at), here - stamp) # the quickest news tells us the most
	_heard_at = here
	_times.append(stamp)
	_rows.append(row)
	while _times.size() > 2 and _times[1] < stamp - KEEPS:
		_times.pop_front()
		_rows.pop_front()


## The newest row, without any gliding. Empty if there hasn't been any news.
func latest() -> PackedFloat32Array:
	return _rows[-1] if _rows else PackedFloat32Array()


## Seconds since we heard anything.
func silence() -> float:
	return clock() - _heard_at


## What to show right now.
func now() -> PackedFloat32Array:
	if _rows.size() < 2:
		return latest()
	var when := clock() - _gap - LATE
	if when <= _times[0]:
		return _rows[0]
	var i := _times.size() - 1
	while _times[i] > when:
		i -= 1
	var from := mini(i, _times.size() - 2)
	var a := _rows[from]
	var b := _rows[from + 1]
	var span := _times[from + 1] - _times[from]
	var share := minf((when - _times[from]) / span, 1.0 + GUESSES / span)
	var row := _rows[i].duplicate()
	for n in _kinds.size():
		if _kinds[n] == Kind.JUMPS and a[n] != b[n]:
			return _rows[i]
	for n in _kinds.size():
		match _kinds[n]:
			Kind.GLIDES: row[n] = lerpf(a[n], b[n], share)
			Kind.TURNS: row[n] = lerp_angle(a[n], b[n], share)
			Kind.CLIMBS: if b[n] >= a[n]: row[n] = lerpf(a[n], b[n], share)
	return row
