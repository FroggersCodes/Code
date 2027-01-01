class_name Breaches
extends Node3D
## The holes in a ship that you can mend yourself: broken planks in the deck, and torn sails. Ship.breached says
## which planks are broken, and this shows them. Once one's mended you can see where.

const PLACES := 8
const NAIL_SECONDS := 2.0
const SEW_SECONDS := 3.2
const TOP := 0.011 # above the deck

signal nailed(place: int) # somebody's just finished with one of them
signal sewn

var spots: Array[Spot] = []
var sail_spot: Spot

var _holes: Array[MeshInstance3D] = []
var _boards: Array[MeshInstance3D] = []
var _shown := 0
var _deck: Array[Transform3D] = []

static var _hole: ArrayMesh
static var _board: ArrayMesh


func _ready() -> void:
	if not _hole:
		var broken := MeshMaker.new(11)
		_draw_hole(broken)
		_hole = broken.build()
		var boards := MeshMaker.new(12)
		_draw_board(boards)
		_board = boards.build()
	for i in PLACES:
		for list: Array[MeshInstance3D] in [_holes, _boards]:
			var part := MeshInstance3D.new()
			part.mesh = _hole if list == _holes else _board
			part.visibility_range_end = 70.0
			part.visible = false
			add_child(part)
			list.append(part)
		var spot := Spot.make("Nail a plank over it", Vector3.ZERO, nailed.emit.bind(i), 2.1)
		spot.hold = NAIL_SECONDS
		spot.hammer = true
		spot.enabled = false
		add_child(spot)
		spots.append(spot)
	sail_spot = Spot.make("Sew up the sail", Vector3.ZERO, sewn.emit, 2.2)
	sail_spot.hold = SEW_SECONDS
	sail_spot.enabled = false
	add_child(sail_spot)


## Finds room for them on a ship.
func fit(shape: ShipShape, model: ShipModel) -> void:
	_deck.clear()
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for room: float in [0.62, 0.45, 0.3, 0.15]: # less and less picky, until they all fit
		for i in 90:
			if _deck.size() == PLACES:
				break
			var t := luck.randf_range(0.06, 0.86)
			var spot := shape.on_deck(t, luck.randf_range(0.3, 0.84) * (1.0 if _deck.size() % 2 == 0 else -1.0))
			spot.y = model.floor_at(spot)
			if not model.is_clear(spot, room) or not model.can_reach(spot) or _deck.any(func(other: Transform3D) -> bool: return other.origin.distance_to(spot) < 1.5):
				continue
			var ahead := spot + Vector3(0.0, 0.0, -0.3)
			var slope := atan2(model.floor_at(ahead) - spot.y, 0.3)
			_deck.append(Transform3D(Basis(Vector3.RIGHT, slope) * Basis(Vector3.UP, luck.randf_range(-0.5, 0.5)), spot + Vector3.UP * TOP))
	for i in PLACES:
		var where := _deck[i] if i < _deck.size() else Transform3D(Basis.IDENTITY, shape.on_deck(0.5, 0.0))
		_holes[i].transform = where
		_boards[i].transform = where
		spots[i].position = where.origin
	sail_spot.position = shape.mast_foot(0) + Vector3.UP * 1.2


## `broken` has a bit for each place. One that's been mended keeps its boards until the ship's been in a village.
func show_holes(broken: int, is_fresh: bool) -> void:
	for i in PLACES:
		var is_open := broken & 1 << i != 0
		if _shown & 1 << i != 0 and not is_open and not is_fresh:
			_boards[i].show()
		elif is_open or is_fresh:
			_boards[i].hide()
		_holes[i].visible = is_open
		spots[i].enabled = is_open
	_shown = broken


static func count(broken: int) -> int:
	var total := 0
	for i in PLACES:
		total += 1 if broken & 1 << i != 0 else 0
	return total


## Where a hole is, in the ship's own space.
func place_of(i: int) -> Vector3:
	return spots[i].position


# --- What they look like --------------------------------------------------------------

static func _draw_hole(model: MeshMaker) -> void:
	var luck := model.random
	# The dark inside, with a ragged edge.
	var ring := PackedVector3Array()
	for i in 18:
		var turn := TAU * i / 18.0
		var out := luck.randf_range(0.78, 1.08)
		ring.append(Vector3(cos(turn) * 0.27 * out, 0.0, sin(turn) * 0.4 * out))
	model.use(Surface.PLAIN, Color("0b0907"))
	for i in 18:
		model.triangle(Vector3.ZERO, ring[i], ring[(i + 1) % 18], Vector3.UP)
	# Splinters stand up all round it, mostly at the ends of the planks.
	for i in 30:
		var turn := luck.randf() * TAU
		var foot := Vector3(cos(turn) * 0.28, -0.01, sin(turn) * 0.42)
		var at_an_end := absf(sin(turn))
		var tip := foot + Vector3(-foot.x * luck.randf_range(-0.5, 0.3), luck.randf_range(0.05, 0.12 + 0.13 * at_an_end), -foot.z * luck.randf_range(-0.25, 0.3))
		model.use(Surface.WOOD, Color("c09a68").darkened(luck.randf_range(0.0, 0.35))).spar(foot, tip, luck.randf_range(0.014, 0.03), 0.002, 4)
	for i in 4: # and a few bits have been thrown about
		var turn := luck.randf() * TAU
		var place := Vector3(cos(turn) * 0.5, 0.012, sin(turn) * 0.62)
		model.place = Transform3D(Basis(Vector3.UP, luck.randf() * TAU), place)
		model.use(Surface.WOOD, Color("a98454")).box(Vector3.ZERO, Vector3(0.05, 0.02, luck.randf_range(0.12, 0.26)), 0.004)
	model.place = Transform3D.IDENTITY


static func _draw_board(model: MeshMaker) -> void:
	var luck := model.random
	for i in 4:
		var turned := Transform3D(Basis(Vector3.UP, PI * 0.5 + luck.randf_range(-0.09, 0.09)), Vector3(luck.randf_range(-0.03, 0.03), 0.014 + 0.002 * i, (i - 1.5) * 0.235))
		model.place = turned
		model.use(Surface.WOOD, Color("c8a674").darkened(0.07 * (i % 3))).box(Vector3.ZERO, Vector3(0.2, 0.028, luck.randf_range(0.82, 0.96)), 0.005)
		model.use(Surface.IRON, Color("3a3d42"))
		for side: float in [-1.0, 1.0]:
			for x: float in [-0.05, 0.05]:
				model.ball(Vector3(x, 0.016, side * 0.36), Vector3(0.022, 0.01, 0.022), 6)
	model.place = Transform3D.IDENTITY
