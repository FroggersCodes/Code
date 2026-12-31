@tool
class_name Crags
## Turns smooth sheets of points into rock faces, for cliffs, caves and tunnels. The bumps depend
## only on where a point is, so sheets that share an edge still fit together.

static var _broad: FastNoiseLite
static var _cracked: FastNoiseLite


## Pushes every point in or out along the way the sheet faces. `size` is how many metres the bumps
## stick out. `calm` takes a point and says how much of that it gets, so that you can keep the rock
## clear of a doorway.
static func rough(rows: Array[PackedVector3Array], size: float, calm := Callable()) -> Array[PackedVector3Array]:
	var rocky: Array[PackedVector3Array] = []
	for i in rows.size():
		var above := rows[maxi(i - 1, 0)]
		var below := rows[mini(i + 1, rows.size() - 1)]
		var here := rows[i]
		var row := PackedVector3Array()
		for j in here.size():
			var out := (below[j] - above[j]).cross(here[mini(j + 1, here.size() - 1)] - here[maxi(j - 1, 0)]).normalized()
			row.append(here[j] + out * bump(here[j]) * size * (calm.call(here[j]) if calm.is_valid() else 1.0))
		rocky.append(row)
	return rocky


## How far rock sticks out at a point, from about -1 to 1.
static func bump(point: Vector3) -> float:
	if not _broad:
		_broad = FastNoiseLite.new()
		_broad.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_broad.frequency = 0.085
		_broad.fractal_octaves = 3
		_cracked = FastNoiseLite.new()
		_cracked.noise_type = FastNoiseLite.TYPE_CELLULAR
		_cracked.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		_cracked.frequency = 0.24
		_cracked.fractal_type = FastNoiseLite.FRACTAL_NONE
		_cracked.domain_warp_enabled = true
		_cracked.domain_warp_amplitude = 1.6
		_cracked.domain_warp_frequency = 0.3
	return _broad.get_noise_3d(point.x, point.y * 1.5, point.z) * 1.15 + _cracked.get_noise_3d(point.x, point.y * 0.7, point.z) * 0.42


## How much light reaches a point: less in the cracks. For MeshMaker's `shade_by`.
static func shade(point: Vector3) -> float:
	return clampf(0.86 + 0.5 * bump(point), 0.45, 1.0)
