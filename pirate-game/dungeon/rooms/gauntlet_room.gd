class_name GauntletRoom
extends Room
## A long corridor full of traps. Three of the four kinds come one after another, with a safe patch
## in between to stop and watch the next lot.

enum Kind { FIRE, ANCHORS, CRUSHERS, SPIKES }

const CALM := 3.4 # metres between one lot and the next
const TIPS := {Kind.FIRE: "their eyes light up before they breathe", Kind.ANCHORS: "walk behind an anchor, not in front of it",
		Kind.CRUSHERS: "a crusher shakes before it drops", Kind.SPIKES: "the tips show first"}

var traps: Array[Trap] = []

var _kinds: Array[int] = []
var _places: Array[Dictionary] = []


func _design() -> void:
	_kinds = [Kind.FIRE, Kind.ANCHORS, Kind.CRUSHERS, Kind.SPIKES]
	for i in range(3, 0, -1):
		var other := random.randi_range(0, i)
		var swap := _kinds[i]
		_kinds[i] = _kinds[other]
		_kinds[other] = swap
	_kinds.pop_back()
	_draft_traps()
	var start := absf(plan.doors[0].at.y) - RoomPlan.DOOR_CLEAR - 1.1
	var room_for_all := start * 2.0
	var long := (room_for_all - CALM * (_kinds.size() - 1.0)) / _kinds.size()
	for i in _kinds.size():
		var from := start - i * (long + CALM)
		_lay(_kinds[i], from, long)
		if i > 0:
			add_lamp(Vector3(0.0, 3.6, from + CALM * 0.5), 10.0, 1.7) # so you can see the next lot coming
	Strongbox.draft(1)


func _draft_traps() -> void:
	FireTrap.draft()
	AnchorTrap.draft()
	CrusherTrap.draft()
	SpikeTrap.draft()


## Puts as many of one kind as there's room for along a stretch of the corridor.
func _lay(kind: int, from: float, long: float) -> void:
	var gap: float = {Kind.FIRE: 2.5, Kind.ANCHORS: 2.7, Kind.CRUSHERS: 2.7, Kind.SPIKES: 2.15}[kind]
	var count := maxi(floori(long / gap), 2)
	var space := long / count
	for i in count:
		var z := from - space * (i + 0.5)
		var ahead: float = {Kind.FIRE: FireTrap.EVERY * 0.5, Kind.ANCHORS: AnchorTrap.EVERY * 0.3, Kind.CRUSHERS: CrusherTrap.EVERY * 0.5, Kind.SPIKES: SpikeTrap.EVERY / 3.0}[kind]
		_places.append({"kind": kind, "z": z, "beat": ahead * i + random.randf_range(0.0, 0.12)})
		take(Vector2(0.0, z), 3.6, false)


func _fill() -> void:
	for place in _places:
		var trap := _make_trap(place)
		trap.beat = place.beat
		trap.hurry = lerpf(0.92, 1.14, plan.depth)
		trap.position = Vector3(0.0, 0.0, place.z)
		trap.made_noise.connect(made_noise.emit)
		traps.append(trap)
		add_child(trap)


func _make_trap(place: Dictionary) -> Trap:
	match place.kind:
		Kind.FIRE: return FireTrap.new()
		Kind.ANCHORS: return AnchorTrap.new()
		Kind.CRUSHERS: return CrusherTrap.new()
	return SpikeTrap.new()


func _tip(kind: int) -> String:
	return TIPS[kind]


func meet() -> void:
	dungeon.explain("Watch for a while before you walk: %s." % _tip(_kinds[0]), 9.0)


func update(delta: float) -> void:
	super(delta)
	for trap in traps:
		trap.update(dungeon)
