@tool
class_name Ladder
extends Node3D
## Something to climb: one on each side of every ship you can board, and some along the piers. It's at
## the height of the sea and goes up Y. You're on its +Z side.

const RUNG := 0.3 # metres between two of them
const WIDE := 0.44
const DEEP := -1.7 # how far down it goes, so you can get hold of it while you're swimming
const BODY := 0.36 # how far in front of the rungs your middle is
const REACH := 1.5 # metres from which you can get hold of it
const TOUCH := 0.62 # close enough to grab it by swimming into it

## The posts to hold onto at the top: how far apart they are, and how far behind the rungs.
const POSTS := Vector3(0.52, 0.0, -0.31)
const POST_HIGH := 0.9

var tall := 1.6 # how high your feet are when you step off at the top
var landing := Vector3.ZERO # where you end up then, in this ladder's own space
var vessel: Ship # what it's fixed to, or null if it isn't a ship


static func make(how_tall: float, inward: float, on: Ship = null) -> Ladder:
	var ladder := Ladder.new()
	ladder.name = "Ladder"
	ladder.tall = how_tall
	ladder.landing = Vector3(0.0, how_tall, -inward)
	ladder.vessel = on
	return ladder


func _ready() -> void:
	add_to_group("ladders")


## Where your feet are when you've climbed this high.
func feet_at(height: float) -> Vector3:
	return Vector3(0.0, height, BODY)


## Halfway through climbing over the top, `share` is 0.5.
func over_the_top(share: float) -> Vector3:
	return feet_at(tall).lerp(landing, smoothstep(0.0, 1.0, share)) + Vector3.UP * 0.16 * sin(share * PI)


## True if somebody at the bottom could get hold of it. `reach` is how far they can stretch.
func is_near(feet: Vector3, reach := REACH) -> bool:
	if not is_in_use():
		return false
	var spot := to_local(feet)
	return Vector2(spot.x, maxf(absf(spot.z - BODY) - 0.1, 0.0)).length() < reach and spot.z > -0.3 and spot.y > DEEP - 0.8 and spot.y < tall - 0.9


## The one under a gangplank is in the way of nothing, but you couldn't get past the plank.
func is_in_use() -> bool:
	return is_visible_in_tree() and (vessel == null or vessel.hull > 0.0 and not vessel.is_under_water() and not is_blocked())


func is_blocked() -> bool:
	return vessel != null and vessel.plank_side != 0.0 and vessel.plank_side == signf(position.x)


## Where a hand or a foot is on a ladder, as metres above the top rung. `feet` is where your feet are, measured the
## same way, and `above` is how far above them it can reach. Right hands take the even rungs and left hands the odd ones,
## so `odd` is 0 or 1. It holds on while you go past it, and then goes up two rungs.
static func hold(feet: float, odd: int, above: float) -> float:
	var steps := (feet + above + odd * RUNG) / (RUNG * 2.0)
	return (floorf(steps) - 1.0 + smoothstep(0.0, 0.4, fposmod(steps, 1.0))) * RUNG * 2.0 - odd * RUNG


## The one that somebody's climbing, going by where their feet are. It can be null.
static func under(feet: Vector3, from: Node) -> Ladder:
	for ladder: Ladder in from.get_tree().get_nodes_in_group("ladders"):
		if ladder.is_visible_in_tree() and World.flat_distance(ladder.global_position, feet) < 1.1:
			return ladder
	return null


## The closest one to a pair of feet that you could climb, or null.
static func nearest(feet: Vector3, from: Node, reach := REACH) -> Ladder:
	var best: Ladder = null
	var closest := INF
	for ladder: Ladder in from.get_tree().get_nodes_in_group("ladders"):
		var away := World.flat_distance(ladder.global_position, feet)
		if away < closest and ladder.is_near(feet, reach):
			closest = away
			best = ladder
	return best


## Posts to hold onto at the top, for a ladder that hasn't got a rail next to it.
static func draw_posts(model: MeshMaker, high: float, wood: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * POSTS.x, high - 0.35, POSTS.z)
		model.use(Surface.WOOD, wood.darkened(0.25)).lathe(foot, PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.055, 0.35 + POST_HIGH - 0.14), Vector2(0.075, 0.35 + POST_HIGH - 0.11), Vector2(0.07, 0.35 + POST_HIGH - 0.03), Vector2(0.0, 0.35 + POST_HIGH)]), 10)


## Two rails and the rungs between them, from `low` up to `high`. The brush has to be where the ladder is. `age` 1 is
## old and crooked.
static func draw(model: MeshMaker, low: float, high: float, wood: Color, age := 0.0) -> void:
	var middle := (low + high) * 0.5
	model.use(Surface.WOOD, wood.darkened(0.12))
	model.along = Vector3.UP
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * (WIDE * 0.5 + 0.025), middle - 0.01, 0.0), Vector3(0.055, high - low - 0.02, 0.09), 0.01)
	model.along = Vector3.ZERO
	var count := int((high - 0.02 - low) / RUNG)
	for i in count + 1:
		var y := high - 0.02 - i * RUNG
		var tilt := 0.02 * age * sin(i * 2.4)
		model.use(Surface.WOOD, wood.lightened(0.1))
		model.spar(Vector3(-WIDE * 0.5 - 0.06, y - tilt, 0.0), Vector3(WIDE * 0.5 + 0.06, y + tilt, 0.0), 0.021, 0.021, 9)
	model.use(Surface.IRON, Color("33363a")) # what holds it on
	var y := high - 0.17
	while y > maxf(low, -0.6):
		for side: float in [-1.0, 1.0]:
			model.box(Vector3(side * (WIDE * 0.5 + 0.025), y, -0.1), Vector3(0.075, 0.05, 0.2), 0.006)
		y -= RUNG * 3.0
