@tool
class_name World
extends Node3D
## The map: every island and rock, in fixed places. Move the islands around in world.tscn.

const SIZE := 2800.0 # metres across, including open sea around the edge
const EDGE := 1150.0 # sail further out than this and the wind turns against you
const SEABED_CELL := 4.0
const DIG_ABOVE := 1.0 # treasure is buried between these heights above the sea
const DIG_BELOW := 12.0
const DIG_ROOM := 2.8 # this far from trees and buildings
const DIG_STEEPEST := 0.36 # and where it's level enough to fight

@export var rock_scene: PackedScene
@export var rock_count := 70
@export var rock_seed := 4
@export_group("Washed up on beaches")
@export var driftwood: Supply
@export var sailcloth: Supply

var islands: Array[Island] = []
var rocks: Array[Rock] = []
## The height of the seabed everywhere, for the ocean shader.
var seabed: ImageTexture


func _ready() -> void:
	for child in get_children():
		if child is Island:
			islands.append(child)
	if not Engine.is_editor_hint():
		_scatter_rocks()
		for island in islands:
			_wash_up(island)
	_draw_seabed()


## The height of the ground or seabed under a point.
func height_at(point: Vector3) -> float:
	var highest := Island.DEEP
	for island in islands:
		var reach := island.radius * 1.6 + 40.0
		if absf(point.x - island.position.x) < reach and absf(point.z - island.position.z) < reach:
			highest = maxf(highest, island.height_at(point))
	return highest


func island_named(island_name: String) -> Island:
	for island in islands:
		if island.display_name == island_name:
			return island
	return null


## True if a ship can float here with `room` metres to spare around it.
func is_open_sea(point: Vector3, room: float) -> bool:
	if height_at(point) > -7.0:
		return false
	for rock in rocks:
		if flat_distance(point, rock.position) < rock.radius + room:
			return false
	return true


## The island whose shore is closest.
func nearest_island(point: Vector3) -> Island:
	var best: Island = null
	var closest := INF
	for island in islands:
		var away := flat_distance(point, island.position) - island.radius
		if away < closest:
			closest = away
			best = island
	return best


## Hides a new treasure on an island you don't already have a scroll for.
func bury_treasure(scrolls: Array[Scroll]) -> Scroll:
	var scroll := Scroll.new()
	scroll.level = Threat.pick()
	_hide_treasure(scroll, _somewhere_new(scrolls))
	return scroll


## If an island has changed since you saved your game, its treasure could be in the sea or
## under a building by now. This moves it.
func check_scrolls(scrolls: Array[Scroll]) -> void:
	for scroll in scrolls:
		var island := island_named(scroll.island)
		if not island or island.harbor:
			_hide_treasure(scroll, _somewhere_new(scrolls))
		elif not island.is_free(scroll.spot.x, scroll.spot.z, DIG_ABOVE, DIG_BELOW, DIG_ROOM, DIG_ROOM, DIG_STEEPEST):
			_hide_treasure(scroll, island)


func _somewhere_new(scrolls: Array[Scroll]) -> Island:
	var known := scrolls.map(func(scroll: Scroll) -> String: return scroll.island)
	return islands.filter(func(island: Island) -> bool:
		return not island.harbor and island.display_name not in known).pick_random()


func _hide_treasure(scroll: Scroll, island: Island) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = randi()
	scroll.island = island.display_name
	scroll.spot = island.random_spot(random, DIG_ABOVE, DIG_BELOW, DIG_ROOM, DIG_ROOM, DIG_STEEPEST)


## Pushes a ship off beaches and piers. Returns true if it touched something.
func keep_afloat(ship: Ship) -> bool:
	var push := Vector3.ZERO
	for point in ship.outline():
		var overlap := _solid_height(point) + ship.type.draft()
		if overlap > 0.0:
			push += (ship.position - point).normalized() * minf(overlap, 1.0) * 0.6
	push.y = 0.0
	if push.is_zero_approx():
		return false
	ship.run_aground(push.limit_length(1.0))
	return true


## Bounces a ship off any rock it's touching. Returns how fast it hit, or 0.
func bounce_off_rocks(ship: Ship) -> float:
	for rock in rocks:
		var overlap := rock.radius + ship.type.beam * 0.5 - ship.distance_to(rock.position)
		if overlap > 0.0:
			var impact := absf(ship.speed)
			ship.bump(rock.position, overlap)
			return impact
	return 0.0


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Like height_at(), but piers count as solid ground too.
func _solid_height(point: Vector3) -> float:
	var height := height_at(point)
	for village: Village in get_tree().get_nodes_in_group("villages"):
		if village.is_on_pier(point, 0.4):
			height = maxf(height, 1.0)
	return height


func _scatter_rocks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = rock_seed
	for attempt in rock_count * 20:
		if rocks.size() >= rock_count:
			break
		var size := random.randf_range(2.5, 6.5)
		var spot := Vector3(random.randf_range(-1.0, 1.0), 0.0, random.randf_range(-1.0, 1.0)) * (EDGE - 60.0)
		if not _is_open_water(spot, size):
			continue
		var rock: Rock = rock_scene.instantiate()
		rock.radius = size
		rock.shape_seed = random.randi()
		rock.position = spot
		add_child(rock)
		rocks.append(rock)


## Leaves wood and cloth on the beaches for you to find.
func _wash_up(island: Island) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = island.shape_seed + 90
	var spots: Array[Vector3] = []
	for i in 2 if island.harbor else 4:
		var best := Vector3.INF
		var furthest := 0.0 # from the others, so they're spread round the island
		for attempt in 6:
			var spot := island.random_spot(random, 0.35, 1.5, 2.0, 2.4)
			if spot.y > 1.5: # there was nowhere
				continue
			var gap := 1000.0
			for other in spots:
				gap = minf(gap, spot.distance_to(other))
			if gap > furthest:
				furthest = gap
				best = spot
		if best == Vector3.INF:
			continue
		spots.append(best)
		var find := Find.new()
		find.look = Find.Look.SAIL if i == 1 else Find.Look.DRIFTWOOD
		find.supply = sailcloth if i == 1 else driftwood
		find.supply_count = 1 if i == 1 else 2
		find.minutes_until_back = 6.0
		find.transform = island.lying_at(best.x, best.z, random.randf() * TAU)
		island.add_child(find)
	for spot in spots: # so no treasure gets buried underneath
		island.keep_clear(spot.x, spot.z, 2.0)


func _is_open_water(spot: Vector3, size: float) -> bool:
	for island in islands:
		if flat_distance(spot, island.position) < island.radius * 1.45 + size + 12.0:
			return false
	for rock in rocks:
		if flat_distance(spot, rock.position) < rock.radius + size + 26.0:
			return false
	for village: Village in get_tree().get_nodes_in_group("villages"):
		var from_pier := village.to_local(spot)
		if absf(from_pier.x) < 45.0 and from_pier.z > 0.0 and from_pier.z < village.pier_end + 190.0:
			return false # keep the way out of the harbour open
	return true


## Copies every island's heights into one picture the ocean shader can read.
func _draw_seabed() -> void:
	var side := int(SIZE / SEABED_CELL)
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	heights.fill(Island.DEEP)
	for island in islands:
		var reach := island.radius * 1.6 + 40.0
		var from := _to_cell(island.position - Vector3(reach, 0.0, reach))
		var to := _to_cell(island.position + Vector3(reach, 0.0, reach))
		for iz in range(from.y, to.y):
			for ix in range(from.x, to.x):
				var spot := Vector3((ix + 0.5) * SEABED_CELL - SIZE * 0.5, 0.0, (iz + 0.5) * SEABED_CELL - SIZE * 0.5)
				var i := iz * side + ix
				heights[i] = maxf(heights[i], island.height_at(spot))
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RF, heights.to_byte_array())
	image.convert(Image.FORMAT_RH)
	seabed = ImageTexture.create_from_image(image)


func _to_cell(point: Vector3) -> Vector2i:
	var side := int(SIZE / SEABED_CELL)
	return Vector2i(
			clampi(int((point.x + SIZE * 0.5) / SEABED_CELL), 0, side),
			clampi(int((point.z + SIZE * 0.5) / SEABED_CELL), 0, side))
