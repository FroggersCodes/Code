class_name Critters
extends MultiMeshInstance3D
## Small animals that wander about and run away from you: crabs on the beaches and chickens in
## the villages. Add one under an Island.

enum Kind { CRAB, CHICKEN }

class Critter:
	var spot := Vector2.ZERO
	var home := Vector2.ZERO
	var facing := 0.0
	var goal := Vector2.ZERO
	var rest := 0.0
	var size := 1.0
	var clock := 0.0 # for legs and pecking

const WANDER: Dictionary[Kind, float] = {Kind.CRAB: 0.9, Kind.CHICKEN: 0.7} # metres per second
const FLEE: Dictionary[Kind, float] = {Kind.CRAB: 3.4, Kind.CHICKEN: 3.8}
const SHY: Dictionary[Kind, float] = {Kind.CRAB: 4.0, Kind.CHICKEN: 2.4} # how close you can get
const ROAM: Dictionary[Kind, float] = {Kind.CRAB: 7.0, Kind.CHICKEN: 8.0}
const NEAR := 75.0

var kind := Kind.CRAB
var island: Island
## They stay inside this circle: x, z and radius. A radius of 0 means anywhere.
var pen := Vector3.ZERO

var _all: Array[Critter] = []
var _lowest := 0.0 # they stay between these two heights
var _highest := 0.0


static func make(of_kind: Kind, on_island: Island, spots: Array[Vector3]) -> Critters:
	var critters := Critters.new()
	critters.kind = of_kind
	critters.island = on_island
	critters._lowest = -0.1 if of_kind == Kind.CRAB else 1.2
	critters._highest = 1.9 if of_kind == Kind.CRAB else 5.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _draw_crab() if of_kind == Kind.CRAB else _draw_chicken()
	many.instance_count = spots.size()
	critters.multimesh = many
	critters.material_override = LowPoly.PAINT
	critters.visibility_range_end = NEAR + island_width(on_island)
	for where in spots:
		var critter := Critter.new()
		critter.spot = Vector2(where.x, where.z)
		critter.home = critter.spot
		critter.goal = critter.spot
		critter.facing = randf() * TAU
		critter.size = randf_range(0.8, 1.25)
		critter.rest = randf() * 5.0
		critters._all.append(critter)
	for i in spots.size():
		critters._show(i)
	return critters


static func island_width(on_island: Island) -> float:
	return on_island.radius * 1.4


## Called once a frame. Animals far away stay still.
func update(player: Player, delta: float) -> void:
	var feet := island.to_local(player.global_position)
	if feet.length() > island.radius * 1.4 + NEAR:
		return
	var you := Vector2(feet.x, feet.z)
	for i in _all.size():
		var critter := _all[i]
		if critter.spot.distance_squared_to(you) < NEAR * NEAR:
			_move(critter, you, delta)
			_show(i)


## The place closest to `ear` where there's one of these.
func nearest_to(ear: Vector3) -> Vector3:
	var closest := Vector3.INF
	for critter in _all:
		var where := island.to_global(island.on_ground(critter.spot.x, critter.spot.y))
		if where.distance_squared_to(ear) < closest.distance_squared_to(ear):
			closest = where
	return closest


func _move(critter: Critter, you: Vector2, delta: float) -> void:
	var from_you := critter.spot - you
	var scared := from_you.length() < SHY[kind]
	if scared:
		critter.goal = critter.spot + from_you.normalized().rotated(randf_range(-0.5, 0.5)) * 3.0
		critter.rest = 0.0
	elif critter.rest > 0.0:
		critter.rest -= delta
		critter.clock += delta
		return
	var to := critter.goal - critter.spot
	if to.length() < 0.15:
		critter.rest = randf_range(1.0, 7.0)
		critter.goal = critter.home + Vector2.from_angle(randf() * TAU) * randf_range(1.0, ROAM[kind])
		critter.clock = randf() * 3.0
		return
	var pace: float = FLEE[kind] if scared or critter.rest < 0.0 else WANDER[kind]
	var next := critter.spot + to.normalized() * pace * delta
	var height := island.ground(next.x, next.y)
	var is_out := pen.z > 0.0 and next.distance_to(Vector2(pen.x, pen.y)) > pen.z
	if is_out or height < _lowest or height > _highest or not island.is_walkable(next.x, next.y):
		critter.goal = critter.home if not scared else critter.spot + from_you.orthogonal().normalized() * 2.0
		critter.home = critter.spot if critter.home.distance_to(critter.spot) > ROAM[kind] * 2.0 else critter.home
		if not scared:
			critter.rest = randf_range(0.5, 2.0)
		return
	critter.spot = next
	critter.clock += delta * pace
	var heading := atan2(-to.x, -to.y)
	if kind == Kind.CRAB:
		heading += PI * 0.5 # crabs walk sideways
	critter.facing = lerp_angle(critter.facing, heading, 1.0 - exp(-9.0 * delta))


func _show(i: int) -> void:
	var critter := _all[i]
	var where := island.on_ground(critter.spot.x, critter.spot.y)
	var turned := Basis(Vector3.UP, critter.facing)
	var is_resting := critter.rest > 0.0
	if kind == Kind.CRAB:
		turned *= Basis(Vector3.BACK, 0.0 if is_resting else 0.12 * sin(critter.clock * 22.0))
	elif is_resting: # pecking at the ground
		turned *= Basis(Vector3.RIGHT, -0.75 * maxf(sin(critter.clock * 7.0), 0.0) * float(sin(critter.clock * 1.3) > 0.0))
	else:
		where.y += 0.05 * absf(sin(critter.clock * 9.0))
	multimesh.set_instance_transform(i, Transform3D(turned.scaled(Vector3.ONE * critter.size), where))


static func _draw_crab() -> Mesh:
	const RED := Color("d2562f")
	var crab := LowPoly.new(5)
	crab.ball(Vector3(0, 0.13, 0), Vector3(0.36, 0.16, 0.26), RED, 7)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var z := -0.05 + i * 0.07
			var knee := Vector3(0.26 * side, 0.18, z * 1.6)
			crab.spar(Vector3(0.14 * side, 0.12, z), knee, 0.018, 0.016, RED.darkened(0.1), 4)
			crab.spar(knee, Vector3(0.34 * side, 0.0, z * 2.0), 0.016, 0.006, RED.darkened(0.2), 4)
		crab.spar(Vector3(0.13 * side, 0.13, -0.08), Vector3(0.2 * side, 0.15, -0.22), 0.025, 0.025, RED, 5)
		crab.ball(Vector3(0.2 * side, 0.17, -0.28), Vector3(0.11, 0.1, 0.16), RED.lightened(0.08), 5)
		crab.spar(Vector3(0.05 * side, 0.18, -0.1), Vector3(0.06 * side, 0.26, -0.13), 0.01, 0.01, RED, 4)
		crab.ball(Vector3(0.06 * side, 0.27, -0.13), Vector3.ONE * 0.045, Color("1c1a18"), 5)
	return crab.build()


static func _draw_chicken() -> Mesh:
	const FEATHERS := Color("f1ead9")
	var hen := LowPoly.new(6)
	hen.ball(Vector3(0, 0.3, 0.02), Vector3(0.24, 0.26, 0.38), FEATHERS, 7)
	hen.triangle(Vector3(-0.06, 0.36, 0.16), Vector3(0.06, 0.36, 0.16), Vector3(0, 0.54, 0.32), FEATHERS.darkened(0.12), Vector3.BACK)
	hen.spar(Vector3(0, 0.36, -0.12), Vector3(0, 0.52, -0.19), 0.075, 0.055, FEATHERS, 6)
	hen.ball(Vector3(0, 0.55, -0.21), Vector3(0.12, 0.13, 0.14), FEATHERS, 6)
	hen.spar(Vector3(0, 0.54, -0.27), Vector3(0, 0.52, -0.34), 0.025, 0.0, Color("e0a030"), 4)
	hen.box(Vector3(0, 0.62, -0.2), Vector3(0.02, 0.06, 0.09), Color("c9382c"))
	hen.box(Vector3(0, 0.47, -0.27), Vector3(0.02, 0.05, 0.03), Color("c9382c"))
	for side: float in [-1.0, 1.0]:
		hen.ball(Vector3(0.12 * side, 0.32, 0.04), Vector3(0.05, 0.17, 0.26), FEATHERS.darkened(0.08), 5)
		hen.spar(Vector3(0.05 * side, 0.2, 0.02), Vector3(0.05 * side, 0.0, 0.0), 0.012, 0.012, Color("e0a030"), 4)
		hen.box(Vector3(0.05 * side, 0.01, -0.03), Vector3(0.07, 0.015, 0.1), Color("e0a030"))
	return hen.build()
