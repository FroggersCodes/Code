@tool
class_name Village
extends Node3D
## A village you can spawn at: a pier, a square, shops and houses. Add one under an Island
## that has a flat_radius. The pier always sticks out of the island's +Z side, so turn the
## island to point the harbour somewhere else.

enum Landmark { LIGHTHOUSE, WINDMILL, WATCHTOWER }

const PIER_WIDTH := 3.8
const PIER_HEIGHT := 1.6
const PIER_REACH := 38.0 # metres past the shore

## Shown when you choose where to spawn.
@export_multiline var about := ""
## Goods this village pays half as much again for.
@export var wants: Array[Good] = []
@export var landmark := Landmark.LIGHTHOUSE
@export var house_count := 7
@export var walls: Array[Color] = [Color("efe7d6"), Color("e6dcc8")]
@export var roofs: Array[Color] = [Color("47708c"), Color("3d5f78")]
@export var trimmings: Array[Color] = [Color("3f7ea6"), Color("7fae9e")]

var island: Island
var pier_start := 0.0
var pier_end := 0.0
## Where each house's front door is, and the ground in front of the shops.
var doors: Array[Vector3] = []
## Things people have to walk around: x, z and radius.
var blocks: Array[Vector3] = []
var center := Vector3.ZERO
var trader_spot := Transform3D.IDENTITY
var map_spot := Transform3D.IDENTITY
var shipwright_spot := Transform3D.IDENTITY

var _model: LowPoly
var _random := RandomNumberGenerator.new()


## Called by the island once its ground is ready.
func build_on(on_island: Island) -> void:
	add_to_group("villages")
	island = on_island
	doors.clear()
	blocks.clear()
	_random.seed = island.shape_seed
	_model = LowPoly.new(island.shape_seed)
	center = island.on_ground(0.0, island.village_z())
	var shore := island.shore(Vector2.DOWN) # Vector2.DOWN is +Z seen from above
	pier_start = shore - 13.0
	pier_end = shore + PIER_REACH

	_add_pier()
	_add_shops()
	_add_houses()
	_add_landmark()
	_add_square()
	_model.place = Transform3D.IDENTITY
	island.add_part(_model.part(), "Village")


## Where a ship ties up: beside the pier with its bow pointing out to sea.
func berth(type: ShipType) -> Vector3:
	return to_global(Vector3(PIER_WIDTH * 0.5 + type.beam * 0.5 + 1.0, 0.0, pier_end - type.length * 0.5 - 1.0))


func berth_heading() -> float:
	return island.global_rotation.y + PI


## Where you appear on the pier, next to a ship in its berth.
func arrival(type: ShipType) -> Vector3:
	return to_global(Vector3(0.0, PIER_HEIGHT, pier_end - type.length * 0.62 - 1.0))


func price_of(good: Good) -> int:
	return roundi(good.value * (1.5 if good in wants else 1.0))


func harbor() -> Vector3:
	return to_global(Vector3(0.0, 0.0, pier_end))


## The height people walk at, counting the pier as ground.
func floor_at(x: float, z: float) -> float:
	var height := island.ground(x, z)
	if absf(x) < PIER_WIDTH * 0.5 and z > pier_start - 2.5:
		height = maxf(height, lerpf(island.ground(0.0, pier_start - 2.5), PIER_HEIGHT, minf((z - pier_start + 2.5) / 2.5, 1.0)))
	return height


func is_on_pier(point: Vector3, margin: float) -> bool:
	var spot := to_local(point)
	return absf(spot.x) < PIER_WIDTH * 0.5 + margin and spot.z > pier_start and spot.z < pier_end + margin


# --- Building it ----------------------------------------------------------------------

## Moves the brush to a spot on the ground, with the front facing another spot.
func _stand(x: float, z: float, face_x: float, face_z: float) -> void:
	_model.place = Transform3D(Basis(Vector3.UP, atan2(face_x - x, face_z - z)), island.on_ground(x, z))


## Makes a box solid. It's measured from where the brush is.
func _solid(middle: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	island.add_solid(box, _model.place * Transform3D(Basis.IDENTITY, middle))


func _add_pier() -> void:
	_model.place = Transform3D.IDENTITY
	var length := pier_end - pier_start
	var middle := Vector3(0.0, PIER_HEIGHT - 0.1, pier_start + length * 0.5)
	_model.box(middle, Vector3(PIER_WIDTH, 0.2, length), Buildings.PLANK, LowPoly.PLANKS_Z)
	_solid(middle, Vector3(PIER_WIDTH, 0.2, length))
	# A ramp at the end so the edge of the planks doesn't trip you up.
	var ramp := ConvexPolygonShape3D.new()
	var foot := island.ground(0.0, pier_start - 2.5) - 0.1
	ramp.points = PackedVector3Array([
		Vector3(-1.9, PIER_HEIGHT, pier_start), Vector3(1.9, PIER_HEIGHT, pier_start),
		Vector3(-1.9, foot, pier_start - 2.5), Vector3(1.9, foot, pier_start - 2.5),
		Vector3(-1.9, foot - 1.0, pier_start), Vector3(1.9, foot - 1.0, pier_start)])
	island.add_solid(ramp, Transform3D.IDENTITY)

	for i in int(length / 4.5) + 1:
		var z := pier_start + 1.0 + i * 4.5
		for side: float in [-1.0, 1.0]:
			var x := side * (PIER_WIDTH * 0.5 - 0.1)
			_model.spar(Vector3(x, -5.0, z), Vector3(x, PIER_HEIGHT + 0.55, z), 0.17, 0.15, Buildings.TIMBER, 7)
		_model.box(Vector3(0.0, PIER_HEIGHT - 0.3, z), Vector3(PIER_WIDTH, 0.22, 0.24), Buildings.TIMBER)
	for i in 3:
		_model.place = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(PIER_WIDTH * -0.5 + 0.2, PIER_HEIGHT, pier_end - 3.0 - i * 15.0))
		Buildings.lamp_post(_model)
	island.add_part(Lamp.make(Vector3(0.0, PIER_HEIGHT + 2.6, pier_end - 11.0), 17.0), "Lamp")
	_model.place = Transform3D.IDENTITY
	for spot: Vector2 in [Vector2(-1.3, 8.0), Vector2(-1.25, 9.1), Vector2(-1.3, 24.0)]:
		var foot_of_barrel := Vector3(spot.x, PIER_HEIGHT, pier_start + spot.y)
		Buildings.barrel(_model, foot_of_barrel)
		_solid(foot_of_barrel + Vector3.UP * 0.45, Vector3(0.6, 0.9, 0.6))
	Buildings.crate(_model, Vector3(-1.2, PIER_HEIGHT + 0.4, pier_start + 25.3), 0.8)
	_solid(Vector3(-1.2, PIER_HEIGHT + 0.4, pier_start + 25.3), Vector3.ONE * 0.8)
	# Tyres hadn't been invented, so rope rolls keep ships off the wood.
	for i in 5:
		var z := pier_end - 2.0 - i * 5.0
		_model.spar(Vector3(PIER_WIDTH * 0.5 + 0.12, 0.4, z), Vector3(PIER_WIDTH * 0.5 + 0.12, 1.3, z), 0.16, 0.16, Color("b59a68"), 6)
	island.keep_clear(0.0, pier_start, 8.0)


func _add_shops() -> void:
	var z := pier_start - 9.0
	_stand(-8.5, z, 0.0, z)
	Buildings.stall(_model, trimmings[0], [Color("d8a03c"), Color("b5483a"), Color("7d9c46"), Color("d9cba8")])
	_solid(Vector3(0.0, 0.5, 0.55), Vector3(3.8, 1.2, 0.95))
	trader_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	for i in 3:
		Buildings.crate(_model, Vector3(2.9, 0.35 + 0.0 * i, -0.9 + i * 0.85), 0.75)
	_solid(Vector3(2.9, 0.4, 0.0), Vector3(0.9, 0.9, 2.6))
	island.keep_clear(-8.5, z, 4.0)

	_stand(8.5, z, 0.0, z)
	Buildings.stall(_model, Color("8b5aa0"), [Color("e8d7ab"), Color("d9c48d"), Color("e8d7ab")])
	_solid(Vector3(0.0, 0.5, 0.55), Vector3(3.8, 1.2, 0.95))
	map_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	island.keep_clear(8.5, z, 4.0)

	_stand(12.5, pier_start + 1.0, 0.0, pier_start + 1.0)
	Buildings.workshop(_model, roofs[0])
	_solid(Vector3(0.0, 1.4, -1.85), Vector3(5.4, 3.0, 0.3))
	_solid(Vector3(0.4, 0.4, -0.9), Vector3(4.8, 0.9, 0.9))
	shipwright_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5))
	island.keep_clear(12.5, pier_start, 5.0)

	island.add_part(Lamp.make(Vector3(0.0, 5.0, z), 17.0), "Lamp")

	# Boats pulled up on the sand, and fish drying.
	for i in 3:
		var x := -11.0 - i * 4.2
		var boat_z := island.shore(Vector2(x, pier_start)) * 0.94 - absf(x) * 0.08
		_model.place = Transform3D(Basis(Vector3.UP, 0.25 * i - 0.2) * Basis(Vector3.BACK, 0.12), island.on_ground(x, boat_z) + Vector3.UP * 0.15)
		Buildings.rowboat(_model, trimmings[i % trimmings.size()])
		_solid(Vector3(0.0, 0.3, 0.0), Vector3(1.4, 0.7, 3.8))
		island.keep_clear(x, boat_z, 3.0)
	_stand(-15.0, pier_start - 3.0, 0.0, pier_start + 20.0)
	Buildings.fish_rack(_model)
	island.keep_clear(-15.0, pier_start - 3.0, 2.0)


func _add_houses() -> void:
	for i in house_count:
		# Spread round the square, leaving the side towards the sea open.
		var angle := lerpf(deg_to_rad(78.0), deg_to_rad(282.0), float(i) / maxi(house_count - 1, 1))
		var away := 22.5 + _random.randf_range(0.0, 3.0)
		var x := sin(angle) * away
		var z := center.z + cos(angle) * away
		_stand(x, z, 0.0, center.z)
		var size := Vector3(_random.randf_range(5.4, 7.4), _random.randf_range(2.5, 3.2), _random.randf_range(4.6, 5.8))
		if i == house_count / 2:
			size = Vector3(9.5, 4.6, 6.5) # the tavern, right behind the square
		Buildings.house(_model, size, walls[i % walls.size()], roofs[i % roofs.size()], trimmings[i % trimmings.size()])
		_solid(Vector3(0.0, 0.4 + size.y * 0.5, 0.0), size + Vector3(0.3, 1.5, 0.3))
		doors.append(_model.place * Vector3(-size.x * 0.225, 0.0, size.z * 0.5 + 1.6))
		if i % 2 == 0:
			var smoke := Smoke.make(1.7, 1.5, 6.0, 14, Color("b9b6b0"))
			smoke.position = _model.place * Vector3(size.x * 0.275, size.y + size.z * 0.74, size.z * -0.225)
			island.add_part(smoke, "Smoke")
		for side: float in [-1.0, 1.0]:
			if _random.randf() < 0.5:
				Buildings.barrel(_model, Vector3(side * (size.x * 0.5 + 0.6), 0.0, size.z * 0.4))
		island.keep_clear(x, z, size.x * 0.75)


func _add_landmark() -> void:
	# On the headland to one side of the harbour, or the hill behind the houses.
	var direction := Vector2(-0.8, 0.6) if landmark == Landmark.LIGHTHOUSE else Vector2(0.62, 0.35)
	var away := island.shore(direction) - (11.0 if landmark == Landmark.LIGHTHOUSE else 16.0)
	var spot := direction.normalized() * away
	_stand(spot.x, spot.y, 0.0, center.z + 30.0)
	match landmark:
		Landmark.LIGHTHOUSE:
			Buildings.lighthouse(_model)
			var beam := LightBeam.new()
			beam.position = _model.place * Vector3(0.0, 14.3, 0.0)
			island.add_part(beam, "LightBeam")
		Landmark.WINDMILL:
			Buildings.windmill(_model, walls[0], roofs[0])
			var blades := LowPoly.new()
			Buildings.windmill_blades(blades)
			var turning := blades.part()
			turning.set_script(preload("res://world/windmill_blades.gd"))
			turning.transform = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.9, 3.1))
			island.add_part(turning, "Blades")
		Landmark.WATCHTOWER: Buildings.watchtower(_model, roofs[0])
	var tower := CylinderShape3D.new()
	tower.radius = 2.8
	tower.height = 12.0
	island.add_solid(tower, _model.place * Transform3D(Basis.IDENTITY, Vector3.UP * 5.0))
	island.keep_clear(spot.x, spot.y, 6.0)


func _add_square() -> void:
	_model.place = Transform3D(Basis.IDENTITY, center)
	Buildings.well(_model)
	var round_well := CylinderShape3D.new()
	round_well.radius = 1.1
	round_well.height = 2.0
	island.add_solid(round_well, Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.8))
	blocks.append(Vector3(center.x, center.z, 1.3))
	for i in 4:
		var angle := TAU * (i + 0.5) / 4.0
		var spot := Vector2(sin(angle) * 11.0, center.z + cos(angle) * 11.0)
		_stand(spot.x, spot.y, 0.0, center.z)
		Buildings.lamp_post(_model)
		blocks.append(Vector3(spot.x, spot.y, 0.2))
	island.add_part(Lamp.make(center + Vector3(0.0, 4.2, 0.0), 24.0, 2.6), "Lamp")
	for i in 5: # crates and barrels dotted about
		var angle := _random.randf_range(1.2, 5.0)
		var spot := island.on_ground(sin(angle) * 16.0, center.z + cos(angle) * 16.0)
		_model.place = Transform3D(Basis(Vector3.UP, angle), spot)
		Buildings.barrel(_model, Vector3.ZERO)
		Buildings.crate(_model, Vector3(0.95, 0.35, 0.1), 0.7)
		var middle := _model.place * Vector3(0.45, 0.0, 0.0)
		blocks.append(Vector3(middle.x, middle.z, 1.1))
	island.keep_clear(0.0, center.z, 20.0)
