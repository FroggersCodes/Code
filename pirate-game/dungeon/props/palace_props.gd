@tool
class_name PalaceProps
## What's left of the Drowned King's palace: sea-worn marble, shells and pearls, with coral on everything.

const MARBLE := Color("c4bfae")
const BRONZE := Color("5b8f7f")
const PEARL := Color("eef3ee")


## A column made of drums that have slid a bit. If it's `broken` the top's gone.
static func column(model: MeshMaker, high: float, thick := 0.5, broken := false, color := MARBLE) -> void:
	var random := model.random
	model.use(Surface.ROCK, color)
	model.box(Vector3(0.0, thick * 0.2, 0.0), Vector3(thick * 3.0, thick * 0.5, thick * 3.0), 0.04)
	model.lathe(Vector3(0.0, thick * 0.4, 0.0), PackedVector2Array([Vector2(thick * 1.36, 0.0), Vector2(thick * 1.42, thick * 0.14), Vector2(thick * 1.3, thick * 0.28), Vector2(thick * 1.1, thick * 0.36), Vector2(thick * 1.14, thick * 0.5), Vector2(thick, thick * 0.6)]), 20)
	var y := thick * 0.9
	var top := high if broken else high - thick * 1.1
	var slip := Vector3.ZERO
	while y < top - 0.02:
		var tall := minf(thick * random.randf_range(1.7, 2.3), top - y)
		if top - y - tall < thick * 0.6:
			tall = top - y
		slip += Vector3(random.randf_range(-1.0, 1.0), 0.0, random.randf_range(-1.0, 1.0)) * thick * 0.05
		_drum(model, Vector3(slip.x, y, slip.z), tall, thick * lerpf(1.0, 0.86, y / maxf(high, 4.0)), broken and is_equal_approx(y + tall, top))
		y += tall
	if broken:
		return
	model.use(Surface.ROCK, color) # a ring of shells holds the roof up
	model.lathe(Vector3(slip.x, top, slip.z), PackedVector2Array([Vector2(thick * 0.86, 0.0), Vector2(thick * 1.0, thick * 0.1), Vector2(thick * 0.92, thick * 0.2), Vector2(thick * 1.4, thick * 0.8)]), 20)
	for i in 8:
		var out := Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0))
		model.ball(Vector3(slip.x, top + thick * 0.5, slip.z) + out * thick * 1.12, Vector3.ONE * thick * 0.62, 8)
	model.box(Vector3(slip.x, top + thick * 0.95, slip.z), Vector3(thick * 3.1, thick * 0.34, thick * 3.1), 0.03)


## One piece of a column, with grooves down it.
static func _drum(model: MeshMaker, foot: Vector3, tall: float, thick: float, snapped: bool) -> void:
	const FLUTES := 14
	var rows: Array[PackedVector3Array] = []
	for share: float in [1.0, 0.94, 0.06, 0.0]:
		var row := PackedVector3Array()
		for i in FLUTES * 2 + 1:
			var angle := -TAU * i / (FLUTES * 2.0)
			var out := thick * (1.0 if i % 2 == 0 else 0.9) * (0.96 if share in [0.0, 1.0] else 1.0)
			var drop := thick * (0.5 + 0.5 * sin(angle * 2.0 + foot.x * 9.0)) * 0.8 if snapped and share > 0.5 else 0.0
			row.append(foot + Vector3(cos(angle) * out, tall * share - drop, sin(angle) * out))
		rows.append(row)
	model.shell(rows)
	var cap := PackedVector3Array(rows[0])
	var middle := Vector3.ZERO
	for i in cap.size() - 1:
		middle += cap[i] / (cap.size() - 1)
	for i in cap.size() - 1:
		model.triangle(middle, cap[i], cap[i + 1], Vector3.UP)


## A scallop shell that stands up with its back against something, facing +Z.
static func shell(model: MeshMaker, size: float, color := Color("d9b7a3"), deep := 0.28) -> void:
	const RIBS := 11
	const STEPS := 6 # across each rib
	var bands := model.paint_by
	model.paint_by = func(point: Vector3) -> Color:
		var out := Vector2(point.x, point.y).length() / size
		return Color.WHITE.lerp(Color(1.25, 1.2, 1.12), smoothstep(-0.2, 0.9, sin(out * 15.0))).lerp(Color(0.66, 0.5, 0.48), smoothstep(0.55, 0.0, out))
	model.use(Surface.HORN, color)
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var out := float(i) / 8.0
		var row := PackedVector3Array()
		for j in RIBS * STEPS + 1:
			var angle := lerpf(-1.28, 1.28, float(j) / (RIBS * STEPS))
			var ridge := sqrt(absf(sin(PI * j / STEPS)))
			var rib := 0.06 * ridge * out
			var long := out * (0.94 + 0.07 * ridge) * (1.0 - 0.06 * absf(angle))
			row.append(Vector3(sin(angle) * long, cos(angle) * long, rib + deep * (1.0 - out) * out * -2.2 - deep * 0.1 * absf(angle)) * size)
		rows.append(row)
	model.slab(rows, 0.03 * size)
	model.paint_by = bands
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(0.14 * side, 0.03, 0.0) * size, Vector3(0.2, 0.15, 0.08) * size, 0.02 * size)


## A pearl that gives light, in a clam on a short column. The light goes `high` + 0.25 m up.
static func pearl_lamp(model: MeshMaker, high := 1.3, tint := Coral.GLOW) -> void:
	column(model, high, 0.24, true)
	var before := model.place
	for side: float in [0.0, PI]:
		model.place = before * Transform3D(Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, 1.05), Vector3(0.0, high - 0.02, 0.0))
		shell(model, 0.42, Color("c9a99a"), 0.34)
	model.place = before
	model.glow = 0.6
	model.use(Surface.GEM, PEARL.lerp(tint, 0.25)).ball(Vector3(0.0, high + 0.2, 0.0), Vector3.ONE * 0.36, 14)
	model.glow = 0.0
