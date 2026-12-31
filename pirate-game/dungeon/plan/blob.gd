class_name Blob
extends RefCounted
## A flat shape: a circle, a box, or a box with round corners. Rooms are made of a few of them
## melted together, and so are the pits and platforms inside.

var at: Vector2
var half: Vector2 # of the box, not counting the round part
var round: float # metres added all the way round. A circle is a box of no size with this around it.

var _right: Vector2
var _down: Vector2


func _init(middle: Vector2, half_size: Vector2, corner: float, turned := 0.0) -> void:
	at = middle
	half = half_size
	round = corner
	_right = Vector2.from_angle(turned)
	_down = Vector2(-_right.y, _right.x)


static func circle(middle: Vector2, radius: float) -> Blob:
	return Blob.new(middle, Vector2.ZERO, radius)


## A box this big, corners included.
static func box(middle: Vector2, size: Vector2, corner := 0.5, turned := 0.0) -> Blob:
	return Blob.new(middle, (size * 0.5 - Vector2.ONE * corner).max(Vector2.ZERO), corner, turned)


## Metres from the edge to a point. It's negative inside.
func away(point: Vector2) -> float:
	point -= at
	if half == Vector2.ZERO:
		return point.length() - round
	var out := Vector2(absf(point.dot(_right)), absf(point.dot(_down))) - half
	return out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0.0) - round


## How far its furthest corner is from a point.
func reach(from := Vector2.ZERO) -> float:
	return at.distance_to(from) + half.length() + round


## Circles that cover it, as x, z and radius. They're for keeping rooms out of each other.
func cover() -> PackedVector3Array:
	var wide := minf(half.x, half.y) + round
	var long := maxf(half.x, half.y) - minf(half.x, half.y)
	var way := _right if half.x > half.y else _down
	var circles := PackedVector3Array()
	var steps := ceili(long / maxf(wide, 0.1))
	for i in steps + 1:
		var spot := at + way * (long * (2.0 * i / steps - 1.0) if steps > 0 else 0.0)
		circles.append(Vector3(spot.x, spot.y, wide * 1.12))
	return circles


## Joins two distances so that the corner between them is `soft` metres round.
static func melt(a: float, b: float, soft: float) -> float:
	var share := clampf(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0)
	return lerpf(b, a, share) - soft * share * (1.0 - share)
