@tool
class_name ShipShape
extends RefCounted
## The lines of a ship, worked out from the numbers in its ShipType. In here `t` is how far
## along it you are: 0 at the stern, 1 at the bow. The bow points along -Z, which is forwards
## in Godot, and everything is measured on the right-hand side. The left is a mirror image.

const RAIL_HEIGHT := 0.95
const RAIL_WIDTH := 0.16
const STERN_DECK := 0.32 # share of the ship's length taken up by the raised back deck
const RACK_DEEP := 0.5
const TOTEM_RAIL := 1.0 # how high the totems stand above the back deck
const GATE := 0.55 # from the middle of the opening in the rail to either side of it

var type: ShipType


func _init(of: ShipType) -> void:
	type = of


## From the middle to the edge of the deck.
func half_width(t: float) -> float:
	var stern := lerpf(0.76, 1.0, smoothstep(0.0, 0.45, t))
	var bow := pow(1.0 - pow(clampf((t - 0.5) / 0.5, 0.0, 1.0), 2.4), 0.72)
	return type.beam * 0.5 * stern * bow


## The main deck. It curves up towards the bow.
func deck_y(t: float) -> float:
	return type.deck_height + type.length * 0.05 * pow(clampf((t - 0.5) / 0.5, 0.0, 1.0), 2.0)


## The top of the rail round the main deck, or round the back deck if it's `raised`.
func rail_y(t: float, raised := false) -> float:
	if not raised:
		return deck_y(t) + RAIL_HEIGHT
	return deck_y(t) + type.stern_deck_height + RAIL_HEIGHT + 0.5 * pow(clampf(1.0 - t / STERN_DECK, 0.0, 1.0), 2.0)


func keel_y(t: float) -> float:
	return -type.draft() * (1.0 - 0.7 * pow(clampf((t - 0.6) / 0.4, 0.0, 1.0), 2.0))


## The bow leans forwards and the stern leans back, so higher points sit further out.
func z(t: float, y: float) -> float:
	y = maxf(y, 0.0)
	var lean := type.length * 0.07 * pow(t, 4.0) * pow(y / type.deck_height, 1.4)
	var rake := 0.1 * y * pow(clampf(1.0 - t / 0.25, 0.0, 1.0), 2.0)
	return type.length * (0.5 - t) - lean + rake


## A point on the outside of the hull. It's round in the middle and sharper at both ends.
func side(t: float, y: float) -> Vector3:
	var wide := half_width(t) + 0.04
	var deck := deck_y(t)
	if y < deck:
		var keel := keel_y(t)
		var up := clampf((y - keel) / (deck - keel), 0.0, 1.0)
		var full := pow(1.0 - pow(1.0 - minf(up * 1.3, 1.0), 2.6), 0.6)
		var sharp := maxf(smoothstep(0.55, 1.0, t) * 0.92, smoothstep(0.34, 0.0, t) * 0.8)
		wide *= lerpf(full, pow(up, 1.25), sharp)
	return Vector3(maxf(wide, 0.07), y, z(t, y))


## Straight out from the hull, level with the sea.
func out(t: float, y: float) -> Vector3:
	var ahead := side(minf(t + 0.01, 1.0), y) - side(maxf(t - 0.01, 0.0), y)
	return (ahead * Vector3(1, 0, 1)).cross(Vector3.UP).normalized()


## The pole sticking out over the bow. 0 is its foot, 1 is its tip.
func bowsprit(along: float) -> Vector3:
	var foot := Vector3(0.0, deck_y(0.93) + 0.5, z(0.93, deck_y(0.93)))
	return foot + Vector3(0.0, type.length * 0.075, -type.length * 0.26) * along


## Where each mast stands.
func masts() -> PackedFloat32Array:
	return [PackedFloat32Array([0.56]), PackedFloat32Array([0.46, 0.74]), PackedFloat32Array([0.42, 0.62, 0.82])][type.masts - 1]


func mast_foot(i: int) -> Vector3:
	var t := masts()[i]
	return Vector3(0.0, deck_y(t), z(t, 0.0))


## The front mast is a little shorter than the others.
func mast_high(i: int) -> float:
	return type.mast_height * (0.9 if i > 0 and i == type.masts - 1 else 1.0)


## The middle of each cannon on one side. The first one keeps clear of the way aboard.
func guns(count: int) -> PackedFloat32Array:
	var spots := PackedFloat32Array()
	var first := maxf(lerpf(STERN_DECK + 0.12, 0.82, 0.5 / count), gate_ends().y + (0.3 * gun_size() + 0.2) / type.length)
	var last := lerpf(STERN_DECK + 0.12, 0.82, (count - 0.5) / count)
	for i in count:
		spots.append(lerpf(first, last, float(i) / maxi(count - 1, 1)))
	return spots


## Cannons are a little bigger on bigger ships.
func gun_size() -> float:
	return clampf(type.beam / 5.2, 0.85, 1.1)


## The steps up to the back deck, seen from above.
func stairs() -> Rect2:
	var run := type.stern_deck_height * 1.25
	var left := -half_width(STERN_DECK) + RAIL_WIDTH
	return Rect2(left, z(STERN_DECK, 0.0) - run, 1.1, run)


## The middle of the opening in the rail where you come aboard, just in front of the stairs. There's one on each
## side, with a ladder going down to the water.
func gate() -> float:
	return STERN_DECK + (stairs().size.y + GATE + 0.06) / type.length


## Where it starts and ends.
func gate_ends() -> Vector2:
	return Vector2(gate() - GATE / type.length, gate() + GATE / type.length)


# --- What stands on deck --------------------------------------------------------------

## The treasure shelves, seen from above. They stand against the wall below the back deck, between the stairs and the
## right-hand rail.
func rack() -> Rect2:
	var left := stairs().end.x + 0.07
	return Rect2(left, z(STERN_DECK, 0.0) - 0.1 - RACK_DEEP, half_width(STERN_DECK) - RAIL_WIDTH - 0.04 - left, RACK_DEEP)


## How many things fit next to each other, and how many levels there are.
func rack_places() -> Vector2i:
	return Vector2i(int(rack().size.x / 0.74), 2 if type.stern_deck_height < 1.0 else 3)


## Where a totem stands: in one of five holes in the railing above the shelves. 0 is the one on the left.
func totem_place(i: int) -> Vector3:
	var left := stairs().end.x + 0.06
	var right := half_width(STERN_DECK) - 0.19
	return Vector3(lerpf(left, right, (i + 0.5) / Totems.PLACES), deck_y(STERN_DECK) + type.stern_deck_height + TOTEM_RAIL, z(STERN_DECK, 0.0))


## A spot on the main deck. `across` goes from -1 at the left-hand rail to 1 at the right.
func on_deck(t: float, across: float) -> Vector3:
	return Vector3(across * (half_width(t) - RAIL_WIDTH), deck_y(t), z(t, deck_y(t)))


func hatch() -> Vector3:
	var t := 0.5 if type.masts > 1 else 0.44
	return Vector3(0.0, deck_y(t), z(t, 0.0) - (0.9 if type.masts > 1 else 0.0))


func barrels() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for offset: Vector2 in [Vector2(0.0, 0.0), Vector2(0.62, 0.12)]:
		spots.append(Vector3(-type.beam * 0.12 + offset.x, deck_y(0.86), z(0.86, 0.0) + offset.y))
	return spots


## Only ships with more than one mast have room for this.
func capstan() -> Vector3:
	var t := (masts()[-1] + 0.86) * 0.5 - 0.03
	return Vector3(0.0, deck_y(t), z(t, 0.0))
