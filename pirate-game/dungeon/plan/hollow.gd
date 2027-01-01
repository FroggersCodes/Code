class_name Hollow
extends RefCounted
## A space inside the mountain, or under the sea: a room or a tunnel. It's only a description, so it can be worked
## out on any thread. Cave turns it into walls. Places are measured from the dungeon's entrance.

## What this part is like. The first three are in the mountain, and the rest are under the sea.
enum Look { MINE, FOUNDRY, HEART, REEF, PALACE, ABYSS }

## Everywhere it could reach, walls included.
var box := AABB()
## The ones that open into this one.
var neighbours: Array[Hollow] = []
var look := Look.MINE
## True for smooth walls of cut stone. The rest is bare rock.
var is_built := false
## How many metres lumps of rock stick out of the walls.
var rough := 1.0
## How round the corner between the walls and the ceiling is, in metres.
var soft := 2.5


func is_sea() -> bool:
	return look >= Look.REEF


## What it's like at one spot: how far that is outside its walls (negative is inside), how high
## the floor and the ceiling are, and how rough the rock is.
func column(_x: float, _z: float) -> Vector4:
	return Vector4(99.0, 0.0, 0.0, 0.0)


## How much light a point gets from lava, from 0 to 1.
func heat(_point: Vector3) -> float:
	return 0.0


## True if the spot is close enough that it's worth asking about.
func covers(x: float, z: float) -> bool:
	return x > box.position.x and x < box.end.x and z > box.position.z and z < box.end.z


## Circles that cover it, as x, z and radius.
func footprint() -> PackedVector3Array:
	return PackedVector3Array()
