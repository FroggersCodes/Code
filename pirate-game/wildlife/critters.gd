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
const SHADOWS := 30.0 # nobody notices a chicken's shadow from further away than this
const HENS: Array[Color] = [Color.WHITE, Color(0.72, 0.49, 0.33), Color(0.5, 0.33, 0.24), Color(0.3, 0.27, 0.27)]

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
	many.use_colors = true
	var model := MeshMaker.new()
	if of_kind == Kind.CRAB:
		AnimalMaker.crab(model)
	else:
		AnimalMaker.hen(model)
	many.mesh = model.build()
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_color(i, HENS.pick_random() if of_kind == Kind.CHICKEN else Color.WHITE.darkened(randf() * 0.3))
	critters.multimesh = many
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
	var closest := NEAR
	for i in _all.size():
		var critter := _all[i]
		var away := critter.spot.distance_to(you)
		if away < NEAR:
			_move(critter, you, delta)
			_show(i)
		closest = minf(closest, away)
	cast_shadow = SHADOW_CASTING_SETTING_ON if closest < SHADOWS else SHADOW_CASTING_SETTING_OFF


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
