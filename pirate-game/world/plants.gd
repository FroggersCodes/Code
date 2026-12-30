@tool
class_name Plants
## Models for trees, bushes and boulders. Each is built once and shared by every island.

enum Kind { PALM, TREE, DEAD_TREE, BUSH, FERN, BOULDER }

const VARIANTS := 3 # different shapes of each kind
const BARK := Color("7d6248")
const LEAF := Color("6c9a42")
const DARK_LEAF := Color("467535")

static var _made: Dictionary[Vector3i, Mesh] = {}


## A model for a kind of plant. The far one has fewer, bigger leaves for when it's far away.
static func mesh(kind: Kind, variant: int, far := false) -> Mesh:
	var key := Vector3i(kind, variant, int(far))
	if not _made.has(key):
		var plant := Plant.new(kind * 10 + variant + 1, far)
		match kind:
			Kind.PALM: _palm(plant)
			Kind.TREE: _tree(plant)
			Kind.DEAD_TREE: _dead_tree(plant)
			Kind.BUSH: _bush(plant, variant)
			Kind.FERN: _fern(plant)
			Kind.BOULDER: _boulder(plant)
		_made[key] = plant.build()
	return _made[key]


## The wood and the leaves are drawn in different ways, so they're built side by side.
class Plant:
	var wood: MeshMaker
	var leaves: MeshMaker
	var random: RandomNumberGenerator
	var far: bool

	func _init(random_seed: int, is_far: bool) -> void:
		wood = MeshMaker.new(random_seed)
		leaves = MeshMaker.new(random_seed)
		random = wood.random
		far = is_far

	func build() -> ArrayMesh:
		return leaves.build(wood.build(), MeshMaker.LEAVES)


static func _palm(plant: Plant) -> void:
	var random := plant.random
	var tall := random.randf_range(6.0, 8.8)
	var bend := random.randf_range(0.7, 2.4)
	var parts := 5 if plant.far else 11
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in parts + 1:
		var t := float(i) / parts
		spine.append(Vector3(bend * t * t, tall * t - 0.15, sin(t * 2.0) * 0.12))
		radii.append(lerpf(0.21, 0.13, t) + 0.17 * pow(1.0 - t, 9.0) + (0.02 if i % 2 else 0.0))
	plant.wood.use(Surface.PALM_BARK, Color("98805f"))
	plant.wood.tube(spine, radii, 6 if plant.far else 11)
	var top := spine[parts]
	if not plant.far:
		plant.wood.use(Surface.THATCH, Color("8a6f48"))
		plant.wood.ball(top + Vector3(0, -0.02, 0), Vector3(0.5, 0.75, 0.5), 9)
		plant.wood.use(Surface.HAIR, Color("6b5134"))
		for i in 5:
			var out := Vector3(cos(i * 1.4), 0.0, sin(i * 1.4)) * 0.27
			plant.wood.ball(top + out + Vector3(0, -0.28 - 0.09 * (i % 2), 0), Vector3(0.27, 0.31, 0.27), 8)
	var fronds := 9 if plant.far else 15
	for i in fronds:
		var young := float(i) / fronds # the oldest leaves hang lowest
		var angle := i * 2.4 + random.randf_range(-0.2, 0.2)
		var color := DARK_LEAF.lerp(Color("7da03f"), young * 0.75 + random.randf() * 0.2)
		if i == 0 and not plant.far:
			color = Color("9a8148") # a dead one
		_frond(plant, top, angle, random.randf_range(2.9, 3.7), lerpf(-0.35, 1.5, young), color)


## One long palm leaf: a rib that arches over with a row of thin blades down each side.
static func _frond(plant: Plant, base: Vector3, angle: float, length: float, lift: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0.0, sin(angle))
	var parts := 6 if plant.far else 16
	var leaves := plant.leaves
	var spots := PackedVector3Array()
	for i in parts + 1:
		var t := float(i) / parts
		spots.append(base + out * length * (t - 0.16 * t * t) + Vector3.UP * (lift * t * 1.5 - (2.1 + lift * 0.5) * t * t))
	for i in parts:
		var t := (i + 0.7) / parts
		var along := (spots[i + 1] - spots[i]).normalized()
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		var reach := (0.95 if plant.far else 0.86) * pow(sin(PI * clampf(t * 0.84 + 0.13, 0.0, 1.0)), 0.7)
		leaves.sway = 0.1 + 0.32 * t
		leaves.light = lerpf(0.55, 1.0, smoothstep(0.0, 0.5, t))
		for way: float in [-1.0, 1.0]:
			var droop := plant.random.randf_range(0.2, 0.5)
			var blade := (side * way + along * 0.75 - up * droop).normalized() * reach
			leaves.use(Surface.PLAIN, color.lightened(plant.random.randf() * 0.12))
			leaves.leaf(spots[i], blade, up + side * way * 0.5, 0.42 if plant.far else 0.17, up * 1.3 + side * way * 0.55, 0.12)
	leaves.sway = 0.2
	leaves.light = 0.9
	leaves.use(Surface.PLAIN, color.lerp(Color("b5a65c"), 0.45))
	for i in range(0, parts - 1, 2): # the rib
		leaves.leaf(spots[i], spots[mini(i + 3, parts)] - spots[i], Vector3.UP, 0.09, Vector3.UP, 0.5)


static func _tree(plant: Plant) -> void:
	var random := plant.random
	var wood := plant.wood
	var tall := random.randf_range(3.0, 4.4)
	var sides := 7 if plant.far else 12
	var lean := Vector3(random.randf_range(-0.4, 0.4), tall, random.randf_range(-0.4, 0.4))
	wood.use(Surface.BARK, BARK)
	wood.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.12, 0), lean * 0.3 + Vector3(0.12, 0, 0), lean * 0.65, lean]),
			PackedFloat32Array([0.62, 0.42, 0.31, 0.26, 0.2]), sides, false)
	if not plant.far:
		for i in 5: # roots
			var angle := i * 1.27 + random.randf() * 0.4
			var out := Vector3(cos(angle), 0.0, sin(angle))
			wood.tube(PackedVector3Array([out * 0.18 + Vector3(0, 0.45, 0), out * 0.5 + Vector3(0, 0.12, 0), out * 1.0 + Vector3(0, -0.16, 0)]),
					PackedFloat32Array([0.16, 0.13, 0.05]), 7, false)
	var crown := lean + Vector3(0, 1.0, 0)
	for i in 7:
		var angle := i * 2.4 + random.randf() * 0.5
		var up := 1.7 if i == 0 else random.randf_range(0.2, 1.2)
		var spread := 0.3 if i == 0 else random.randf_range(1.2, 1.9)
		var end := lean + Vector3(cos(angle) * spread, up, sin(angle) * spread)
		var start := lean * random.randf_range(0.62, 0.96)
		wood.tube(PackedVector3Array([start, start.lerp(end, 0.5) + Vector3(0, -0.12, 0), end]), PackedFloat32Array([0.15, 0.1, 0.04]), 5 if plant.far else 7, false)
		_leaf_ball(plant, end, random.randf_range(1.15, 1.5), crown, 16 if plant.far else 96, 1.05 if plant.far else 0.52,
				LEAF.lerp(DARK_LEAF, random.randf() * 0.7))


## A round clump of leaves, darker inside and underneath.
static func _leaf_ball(plant: Plant, middle: Vector3, size: float, crown: Vector3, count: int, length: float, color: Color) -> void:
	var random := plant.random
	var leaves := plant.leaves
	plant.wood.use(Surface.TURF, color.darkened(0.25)) # fills the gaps between leaves
	plant.wood.light = 0.75
	plant.wood.ball(middle, Vector3(1.0, 0.8, 1.0) * size * (1.6 if plant.far else 1.3), 7 if plant.far else 9, 0.12)
	plant.wood.light = 1.0
	leaves.sway = 0.07
	for i in count:
		# Evenly spread over a ball: the golden angle, turned by a bit of luck.
		var height := 1.0 - 1.9 * (i + 0.5) / count
		var around := i * 2.39996 + random.randf() * 0.5
		var flat := sqrt(maxf(1.0 - height * height, 0.0))
		var out := Vector3(cos(around) * flat, height, sin(around) * flat)
		var spot := middle + out * Vector3(1.0, 0.82, 1.0) * size * random.randf_range(0.78, 1.0)
		# They overlap like shingles, hanging down and a little away from the middle.
		var loose := Vector3(random.randf_range(-1, 1), random.randf_range(-1.3, 0.3), random.randf_range(-1, 1))
		var hang := (loose.slide(out).normalized() + out * random.randf_range(0.15, 0.6)).normalized()
		spot -= hang * length * 0.45
		var lit := (out * 0.6 + (spot - crown).normalized() * 0.6 + Vector3(0, 0.25, 0)).normalized()
		leaves.light = clampf(0.72 + 0.25 * out.y + 0.18 * (spot - crown).length() / 2.0, 0.45, 1.0)
		leaves.use(Surface.PLAIN, color.lerp(Color("a3b54e"), random.randf() * 0.24).darkened(random.randf() * 0.12))
		leaves.leaf(spot, hang * length * random.randf_range(0.8, 1.2), out, length * 0.6, lit)


static func _dead_tree(plant: Plant) -> void:
	var random := plant.random
	var wood := plant.wood
	var tall := random.randf_range(3.2, 5.4)
	var top := Vector3(random.randf_range(-0.9, 0.9), tall, random.randf_range(-0.9, 0.9))
	var sides := 6 if plant.far else 10
	wood.use(Surface.BARK, Color("7a7168"))
	var spine := PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.15, 0), top * 0.35 + Vector3(0.14, 0, -0.1), top * 0.68 + Vector3(-0.1, 0, 0.1), top])
	wood.tube(spine, PackedFloat32Array([0.55, 0.34, 0.24, 0.15, 0.03]), sides, false)
	for i in 4 if plant.far else 8:
		var from := spine[2].lerp(top, random.randf_range(0.0, 0.8))
		var angle := i * 2.4
		var out := Vector3(cos(angle), random.randf_range(0.35, 1.0), sin(angle)) * random.randf_range(0.8, 1.7)
		var elbow := from + out * 0.55 + Vector3(0, -0.12, 0)
		var end := from + out + Vector3(0, 0.25, 0)
		wood.tube(PackedVector3Array([from, elbow, end]), PackedFloat32Array([0.1, 0.06, 0.01]), 5, false)
		if not plant.far:
			var twig := out.rotated(Vector3.UP, 1.1) * 0.4 + Vector3(0, 0.2, 0)
			wood.tube(PackedVector3Array([elbow, elbow + twig]), PackedFloat32Array([0.045, 0.006]), 4, false)


static func _bush(plant: Plant, variant: int) -> void:
	var random := plant.random
	var color := LEAF.lerp(DARK_LEAF, random.randf())
	var petal: Color = [Color("d6456a"), Color("f0b93a"), Color("f2ede0")][variant % 3]
	for i in 3:
		var size := random.randf_range(0.5, 0.75)
		var middle := Vector3(cos(i * 2.1) * 0.45, size * 0.62, sin(i * 2.1) * 0.45)
		_leaf_ball(plant, middle, size, Vector3(0, -0.2, 0), 10 if plant.far else 44, 0.56 if plant.far else 0.3, color)
		if variant == 2 or plant.far:
			continue
		for j in 6: # flowers
			var out := Vector3(cos(j * 2.2 + i), random.randf_range(0.35, 1.0), sin(j * 2.2 + i)).normalized()
			var spot := middle + out * Vector3(1.0, 0.8, 1.0) * size * 1.12
			plant.leaves.light = 1.0
			for k in 5:
				var turn := k * TAU / 5.0
				var side := out.cross(Vector3.RIGHT).normalized().rotated(out, turn)
				plant.leaves.use(Surface.PLAIN, petal)
				plant.leaves.leaf(spot, (side + out * 0.35) * 0.1, out, 0.085, out, 0.1)


static func _fern(plant: Plant) -> void:
	var random := plant.random
	var parts := 3 if plant.far else 8
	for i in 5 if plant.far else 9:
		var angle := i * TAU / 9.0 * (1.8 if plant.far else 1.0) + random.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var length := random.randf_range(0.7, 1.05)
		var rise := random.randf_range(0.75, 1.1)
		var color := Color("6f9a45").lerp(DARK_LEAF, random.randf() * 0.7)
		for j in parts:
			var t := (j + 1.0) / (parts + 1)
			var spot := out * length * t + Vector3.UP * (rise * t - 0.85 * rise * t * t)
			var along := (out * length + Vector3.UP * (rise - 1.7 * rise * t)).normalized()
			var side := along.cross(Vector3.UP).normalized()
			var up := side.cross(along)
			plant.leaves.sway = 0.03 + 0.06 * t
			plant.leaves.light = lerpf(0.4, 1.0, t)
			plant.leaves.use(Surface.PLAIN, color.lightened(random.randf() * 0.1))
			var reach := 0.34 * sin(PI * (0.2 + 0.75 * t)) * (1.4 if plant.far else 1.0)
			for way: float in [-1.0, 1.0]:
				plant.leaves.leaf(spot, (side * way + along * 0.5 - up * 0.15) * reach, up, 0.2 if plant.far else 0.095, up + side * way * 0.3, 0.1)


static func _boulder(plant: Plant) -> void:
	var size := plant.random.randf_range(1.5, 2.6)
	var sides := 9 if plant.far else 20
	plant.wood.use(Surface.ROCK, Color("8f8a7e"))
	plant.wood.ball(Vector3(0.0, size * 0.2, 0.0), Vector3(size, size * 0.82, size * 0.86) * 1.06, sides, 0.34)
	plant.wood.ball(Vector3(size * 0.62, size * 0.06, size * 0.24), Vector3(0.5, 0.42, 0.55) * size, sides, 0.34)
	if not plant.far:
		plant.wood.ball(Vector3(-size * 0.5, 0.0, size * 0.5), Vector3(0.3, 0.24, 0.26) * size, 10, 0.3)
