@tool
class_name Clay
## Sculpts rounded things like skulls and faces. Shapes are functions that say how far a point
## is from their surface, and is below 0 inside. That makes it easy to melt them together or
## carve them out of each other. Then sculpt() finds where the surface is.

@warning_ignore_start("integer_division")


## Turns a shape into rows of points for MeshMaker.shell(). `solid` takes a point and returns
## how far away the surface is. It has to surround the middle and look the same on both sides.
## `ups` is how high each row is, in degrees. Rows have more points at the front, which is -Z.
static func sculpt(solid: Callable, columns: int, ups: PackedFloat32Array, reach := 0.85) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for degrees in ups:
		var row := PackedVector3Array()
		var up := deg_to_rad(degrees)
		for j in columns / 2 + 1: # one half, from the back to the front
			var around := PI * pow(1.0 - 2.0 * j / columns, 1.5)
			var out := Vector3(sin(around) * cos(up), sin(up), -cos(around) * cos(up))
			var away := reach
			for i in 24: # walk inwards until we hit something
				var gap: float = solid.call(out * away)
				if gap < 0.0015:
					break
				away -= gap * 0.75
			row.append(out * away)
		for j in range(columns / 2 - 1, -1, -1):
			row.append(row[j] * Vector3(-1, 1, 1))
		rows.append(row)
	return rows


static func egg(point: Vector3, middle: Vector3, size: Vector3) -> float:
	var near := ((point - middle) / size).length()
	return near * (near - 1.0) / maxf(((point - middle) / (size * size)).length(), 0.0001)


static func block(point: Vector3, middle: Vector3, half: Vector3, rounded: float) -> float:
	var out := (point - middle).abs() - half
	return out.max(Vector3.ZERO).length() + minf(out[out.max_axis_index()], 0.0) - rounded


static func bar(point: Vector3, from: Vector3, to: Vector3, thick: float) -> float:
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, from, to)) - thick


## Joins two shapes with a soft edge.
static func melt(a: float, b: float, soft: float) -> float:
	var mix := clampf(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0)
	return lerpf(b, a, mix) - soft * mix * (1.0 - mix)


static func carve(gap: float, hole: float, soft: float) -> float:
	return -melt(-gap, hole, soft)
