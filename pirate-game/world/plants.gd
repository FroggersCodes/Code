@tool
class_name Plants
## Models for trees, bushes, grass and boulders. Each is built once and shared by every island.

enum Kind { PALM, TREE, DEAD_TREE, BUSH, GRASS, BOULDER }

const TRUNK := Color("9a7a52")
const LEAF := Color("4f9440")
const DARK_LEAF := Color("37753a")

static var _made: Dictionary[Vector2i, Mesh] = {}


## There are three variants (0 to 2) of everything, so they don't all look the same.
static func mesh(kind: Kind, variant: int) -> Mesh:
	var key := Vector2i(kind, variant)
	if not _made.has(key):
		var model := LowPoly.new(kind * 10 + variant + 1)
		match kind:
			Kind.PALM: _palm(model)
			Kind.TREE: _tree(model)
			Kind.DEAD_TREE: _dead_tree(model)
			Kind.BUSH: _bush(model)
			Kind.GRASS: _grass(model)
			Kind.BOULDER: _boulder(model)
		_made[key] = model.build()
	return _made[key]


static func _palm(model: LowPoly) -> void:
	var tall := model.random.randf_range(6.0, 8.5)
	var bend := model.random.randf_range(0.8, 2.2)
	const PARTS := 6
	var spine: Array[Vector3] = []
	for i in PARTS + 1:
		var t := float(i) / PARTS
		spine.append(Vector3(bend * t * t, tall * t, 0.0))
	for i in PARTS:
		var t := float(i) / PARTS
		model.sway = 0.12 * t * t
		model.spar(spine[i], spine[i + 1], lerpf(0.26, 0.13, t), lerpf(0.23, 0.12, t), TRUNK.darkened(0.12 * (i % 2)), 6)
	var top := spine[PARTS]
	for i in 4:
		model.ball(top + Vector3(cos(i * 1.7) * 0.24, -0.2, sin(i * 1.7) * 0.24), Vector3.ONE * 0.28, Color("5b4028"), 5)
	var fronds := 9
	for i in fronds:
		var angle := TAU * i / fronds + model.random.randf_range(-0.2, 0.2)
		var length := model.random.randf_range(2.8, 3.7)
		_frond(model, top, angle, length, model.random.randf_range(0.3, 1.0), LEAF if i % 2 == 0 else DARK_LEAF)


## One long leaf that arches up and then droops.
static func _frond(model: LowPoly, base: Vector3, angle: float, length: float, lift: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0.0, sin(angle))
	var across := Vector3(-out.z, 0.0, out.x)
	const PARTS := 5
	for i in PARTS:
		var a := float(i) / PARTS
		var b := float(i + 1) / PARTS
		var from := base + out * length * a + Vector3.UP * (lift * a * 2.2 - 3.0 * a * a)
		var to := base + out * length * b + Vector3.UP * (lift * b * 2.2 - 3.0 * b * b)
		var from_width := 0.62 * sin(PI * clampf(a * 0.86 + 0.12, 0.0, 1.0))
		var to_width := 0.62 * sin(PI * clampf(b * 0.86 + 0.12, 0.0, 1.0))
		model.sway = 0.14 + 0.34 * b
		for side: float in [-1.0, 1.0]:
			var droop := Vector3.DOWN * 0.24
			model.quad(from, to, to + across * side * to_width + droop, from + across * side * from_width + droop,
					color.darkened(0.08 if side > 0.0 else 0.0), Vector3.UP)


static func _tree(model: LowPoly) -> void:
	var tall := model.random.randf_range(3.2, 5.0)
	model.sway = 0.03
	model.spar(Vector3.ZERO, Vector3(0.2, tall, 0.1), 0.34, 0.2, Color("6f5138"), 7)
	model.spar(Vector3(0.1, tall * 0.65, 0.0), Vector3(1.3, tall * 1.05, 0.4), 0.14, 0.08, Color("6f5138"), 5)
	model.sway = 0.1
	for i in 5:
		var angle := i * 2.4
		var spread := 0.0 if i == 0 else 1.4
		var center := Vector3(cos(angle) * spread, tall + model.random.randf_range(0.2, 1.4), sin(angle) * spread)
		var size := model.random.randf_range(2.2, 3.4)
		model.ball(center, Vector3(size, size * 0.72, size), LEAF.lerp(DARK_LEAF, model.random.randf()), 7, 0.14)


static func _dead_tree(model: LowPoly) -> void:
	const BARK := Color("6b6258")
	var tall := model.random.randf_range(3.0, 5.0)
	var bend := Vector3(model.random.randf_range(-0.6, 0.6), tall, model.random.randf_range(-0.6, 0.6))
	model.spar(Vector3.ZERO, bend * 0.6, 0.3, 0.18, BARK, 6)
	model.spar(bend * 0.6, bend, 0.18, 0.05, BARK, 6)
	for i in 5:
		var from := bend * model.random.randf_range(0.45, 0.85)
		var angle := i * 2.2
		var out := Vector3(cos(angle), model.random.randf_range(0.5, 1.1), sin(angle)) * model.random.randf_range(0.9, 1.7)
		model.spar(from, from + out, 0.09, 0.02, BARK, 5)
		model.spar(from + out * 0.6, from + out * 0.6 + out.rotated(Vector3.UP, 1.0) * 0.4, 0.05, 0.01, BARK, 4)


static func _bush(model: LowPoly) -> void:
	model.sway = 0.05
	for i in 3:
		var size := model.random.randf_range(0.7, 1.3)
		var center := Vector3(cos(i * 2.1) * 0.4, size * 0.28, sin(i * 2.1) * 0.4)
		model.ball(center, Vector3(size, size * 0.8, size), LEAF.lerp(DARK_LEAF, model.random.randf()), 6, 0.18)
	if model.random.randf() < 0.7:
		var petal: Color = [Color("e8556d"), Color("f2c14e"), Color("f4efe2")][model.random.randi() % 3]
		for i in 6:
			var angle := i * 1.1
			model.ball(Vector3(cos(angle) * 0.6, 0.45 + 0.2 * sin(i * 3.0), sin(angle) * 0.6), Vector3.ONE * 0.13, petal, 4)


static func _grass(model: LowPoly) -> void:
	for i in 7:
		var angle := i * 2.4
		var base := Vector3(cos(angle), 0.0, sin(angle)) * model.random.randf_range(0.05, 0.3)
		var across := Vector3(-sin(angle * 1.7), 0.0, cos(angle * 1.7)) * 0.05
		var tip := base * 1.8 + Vector3.UP * model.random.randf_range(0.3, 0.6)
		model.sway = 0.08
		model.triangle(base - across, base + across, tip, LEAF.lightened(0.12 * model.random.randf()), Vector3.UP)


static func _boulder(model: LowPoly) -> void:
	const STONE := Color("8f8a7e")
	var size := model.random.randf_range(1.5, 2.6)
	model.ball(Vector3(0.0, size * 0.22, 0.0), Vector3(size, size * 0.8, size * 0.85), STONE, 7, 0.16)
	model.ball(Vector3(size * 0.55, size * 0.1, size * 0.2), Vector3.ONE * size * 0.45, STONE.darkened(0.1), 6, 0.16)
