@tool
class_name Wares
## Everything you can carry, and what it looks like when it's lying about, in your arms or on a shelf.

## Friends' games have the same list, so they can go by number. New ones go at the end.
const ALL: Array[Good] = [
	preload("res://loot/goods/sugar.tres"), preload("res://loot/goods/rum.tres"), preload("res://loot/goods/spices.tres"), preload("res://loot/goods/silk.tres"),
	preload("res://loot/goods/pearl.tres"), preload("res://loot/goods/ruby.tres"), preload("res://loot/goods/skull.tres"), preload("res://loot/goods/idol.tres"),
	preload("res://loot/goods/chest_1.tres"), preload("res://loot/goods/chest_2.tres"), preload("res://loot/goods/chest_3.tres"), preload("res://loot/goods/chest_4.tres"), preload("res://loot/goods/chest_5.tres"),
	preload("res://loot/goods/drowned_chest.tres"), preload("res://loot/goods/strongbox.tres"),
	preload("res://loot/goods/ember_totem.tres"), preload("res://loot/goods/tide_totem.tres"),
]
## From plain wood to solid gold.
const CHESTS: Array[Good] = [
	preload("res://loot/goods/chest_1.tres"), preload("res://loot/goods/chest_2.tres"), preload("res://loot/goods/chest_3.tres"), preload("res://loot/goods/chest_4.tres"), preload("res://loot/goods/chest_5.tres"),
]
const IDOL := preload("res://loot/goods/idol.tres")
const PEARL := preload("res://loot/goods/pearl.tres")
const DROWNED := preload("res://loot/goods/drowned_chest.tres")
const STRONGBOX := preload("res://loot/goods/strongbox.tres") # Captain Bell's, and nobody would dare buy it
const RUBY := preload("res://loot/goods/ruby.tres")
const FULL: Array[int] = [180, 300, 550, 1000] # gold that takes a better chest

const CHEST_SIZE := 0.75 # Riches draws them bigger than anybody could lift
const IDOL_SIZE := 0.76
const CRATE := Vector3(0.58, 0.33, 0.44)
const SKULL := 0.19

static var _meshes: Dictionary[Array, ArrayMesh] = {}


## The kind of chest you'd keep that much gold in.
static func chest(gold: int) -> Good:
	var rank := 0
	while rank < FULL.size() and gold >= FULL[rank]:
		rank += 1
	return CHESTS[rank]


## How big it is when you've got your arms round it.
static func size_of(good: Good) -> Vector3:
	match good.look:
		Good.Look.CHEST, Good.Look.DROWNED: return Vector3(Riches.WIDE + 0.05, 0.82, Riches.DEEP + 0.05) * CHEST_SIZE
		Good.Look.IDOL: return Vector3(0.4, 0.9, 0.34) * IDOL_SIZE
		Good.Look.STRONGBOX: return Vector3(0.68, 0.5, 0.48)
		Good.Look.EMBER_TOTEM, Good.Look.TIDE_TOTEM: return Vector3(0.3, TotemMaker.HIGH, 0.26)
	return CRATE + Vector3(0.02, 0.1, 0.02)


## Standing on the ground and facing +Z. Small things are in a casket, or in a dish if they're `on_a_shelf`.
static func mesh(good: Good, count := 1, on_a_shelf := false) -> ArrayMesh:
	count = clampi(count, 1, Prize.IN_A_DISH) if on_a_shelf and good.kind == Good.Kind.TRINKET else 1
	var key := [good.resource_path, count, on_a_shelf and good.kind == Good.Kind.TRINKET]
	if key not in _meshes:
		var model := MeshMaker.new(3)
		if key[2]:
			_dish(model, good, count)
		else:
			draw(model, good)
		_meshes[key] = model.build()
	return _meshes[key]


static func draw(model: MeshMaker, good: Good) -> void:
	var before := model.place
	match good.look:
		Good.Look.CHEST:
			model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * CHEST_SIZE), Vector3(0.0, 0.0, 0.0))
			Riches.chest(model, 0.0, good.rank)
		Good.Look.DROWNED:
			_drowned_chest(model)
		Good.Look.STRONGBOX:
			_strongbox(model)
		Good.Look.EMBER_TOTEM, Good.Look.TIDE_TOTEM:
			TotemMaker.draw(model, good.look)
		Good.Look.IDOL:
			model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * IDOL_SIZE), Vector3.ZERO)
			Riches.idol(model)
		Good.Look.SKULL, Good.Look.GEM, Good.Look.PEARL:
			_casket(model, good)
		_:
			_crate(model, good)
	model.place = before


## It's been down there so long that the reef thinks it's a rock.
static func _drowned_chest(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * CHEST_SIZE), Vector3.ZERO)
	Riches.chest(model, 0.0, Riches.DROWNED)
	var top := 0.79
	Coral.clump(model, Coral.on(Vector3(-0.36, top - 0.07, -0.02), Vector3(-0.35, 1.0, -0.1)), 0.3, 0.17, 5, 0.8)
	Coral.grow(model, Coral.Kind.BRAIN, Coral.on(Vector3(0.44, top - 0.12, -0.06), Vector3(0.5, 1.0, 0.0)), 0.26, Coral.PINK)
	Coral.grow(model, Coral.Kind.STAR, Coral.on(Vector3(0.1, top + 0.005, 0.06), Vector3(0.0, 1.0, 0.18), 0.4), 0.27, Coral.ORANGE)
	Coral.grow(model, Coral.Kind.FINGERS, Coral.on(Vector3(0.53, 0.06, 0.34), Vector3(0.5, 1.0, 0.5)), 0.3, Coral.YELLOW)
	for spot: Vector3 in [Vector3(-0.2, 0.28, 0.36), Vector3(0.24, 0.16, 0.36), Vector3(-0.5, 0.14, 0.36)]:
		Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(spot, Vector3.BACK, spot.x * 9.0), 0.42, Color.WHITE)
	Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(Vector3(0.55, 0.3, 0.1), Vector3.RIGHT), 0.5, Color.WHITE)
	model.place = before


## Iron all over, with three locks and a brass bell on the lid.
static func _strongbox(model: MeshMaker) -> void:
	const WIDE := 0.62
	const DEEP := 0.42
	const HIGH := 0.4
	const DARK := Color("39434a")
	model.use(Surface.IRON, Color("56636b")).box(Vector3(0.0, HIGH * 0.5, 0.0), Vector3(WIDE, HIGH, DEEP), 0.012)
	model.use(Surface.IRON, DARK)
	for y: float in [0.03, 0.27, HIGH - 0.015]:
		model.box(Vector3(0.0, y, 0.0), Vector3(WIDE + 0.024, 0.045, DEEP + 0.024), 0.006)
	for x: float in [-0.22, 0.0, 0.22]:
		model.box(Vector3(x, HIGH * 0.5, 0.0), Vector3(0.05, HIGH + 0.02, DEEP + 0.03), 0.006)
	for side: float in [-1.0, 1.0]: # a handle at each end
		var ring := PackedVector3Array()
		for i in 9:
			var turn := PI * i / 8.0
			ring.append(Vector3(side * (WIDE * 0.5 + 0.012 + 0.035 * sin(turn)), 0.235 - 0.02 * sin(turn), 0.075 * cos(turn)))
		var thick := PackedFloat32Array()
		thick.resize(ring.size())
		thick.fill(0.011)
		model.tube(ring, thick, 6)
	for z: float in [-1.0, 1.0]:
		for x: float in [-0.285, -0.11, 0.11, 0.285]:
			for y: float in [0.03, 0.27]:
				model.use(Surface.IRON, Color("7b878d")).ball(Vector3(x, y, z * (DEEP * 0.5 + 0.014)), Vector3(0.022, 0.022, 0.014), 8)
	for x: float in [-0.11, 0.0, 0.11]: # one for each time she changed her mind
		model.use(Surface.POLISHED, Color("b08a35")).box(Vector3(x * 1.35, 0.2, DEEP * 0.5 + 0.022), Vector3(0.07, 0.085, 0.018), 0.006)
		model.use(Surface.PLAIN, Color("17130e")).box(Vector3(x * 1.35, 0.195, DEEP * 0.5 + 0.0315), Vector3(0.011, 0.032, 0.002), 0.0)
	model.use(Surface.POLISHED, Color("c19a3d")).lathe(Vector3(0.0, HIGH + 0.004, 0.0), PackedVector2Array([Vector2(0.0, 0.085), Vector2(0.018, 0.083), Vector2(0.034, 0.066), Vector2(0.041, 0.035), Vector2(0.06, 0.006), Vector2(0.06, 0.0), Vector2(0.0, 0.0)]), 18)


# --- Small things ---------------------------------------------------------------------

## A little chest with its lid open.
static func _casket(model: MeshMaker, good: Good) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Vector3.ZERO)
	Riches.chest(model, 1.75, 2)
	model.place = before
	for i in 5:
		var out := Vector2.from_angle(i * 2.4) * 0.05 * i
		_one(model, good, Vector3(out.x * 0.9, 0.22 + 0.012 * (i % 2), out.y * 0.5), 0.75, i)


static func _dish(model: MeshMaker, good: Good, count: int) -> void:
	if good.look == Good.Look.SKULL:
		for i in count: # three, and two more on top of them
			var is_above := i > 2
			var x := (i - 3.5) * 0.2 if is_above else [0.0, -0.2, 0.2][i] as float
			_one(model, good, Vector3(x if count > 1 else 0.0, 0.085 + (0.165 if is_above else 0.0), 0.02 * sin(i * 3.0)), 1.0, i)
		return
	model.use(Surface.WOOD, Color("6d4526")).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.115, 0.014), Vector2(0.19, 0.055), Vector2(0.215, 0.085), Vector2(0.2, 0.086), Vector2(0.1, 0.035), Vector2(0.0, 0.03)]), 24)
	for i in count:
		var out := Vector2.ZERO if count == 1 else Vector2.from_angle(TAU * i / count + 0.5) * (0.062 + 0.008 * count)
		_one(model, good, Vector3(out.x, 0.085, out.y), 1.0, i)


static func _one(model: MeshMaker, good: Good, where: Vector3, size: float, which: int) -> void:
	match good.look:
		Good.Look.GEM:
			Riches.gem(model, where + Vector3.UP * 0.015, 0.13 * size, good.color, Vector3(0.35 * sin(which * 2.1), 1.0, 0.35 + 0.2 * cos(which * 1.7)))
		Good.Look.PEARL:
			model.glow = 0.12
			model.use(Surface.GEM, Color("e9e4ea")).ball(where + Vector3.UP * 0.01, Vector3.ONE * 0.105 * size, 16)
			model.glow = 0.0
		Good.Look.SKULL:
			var before := model.place
			model.place = before * Transform3D(Basis(Vector3.UP, PI + 0.3 * sin(which * 2.3)), where)
			Bones.skull(model, SKULL * size, Bones.OLD_BONE, 0.6)
			Bones.eyes(model, SKULL * size, Color("5dffb0"))
			model.place = before


# --- Crates ---------------------------------------------------------------------------

## An open crate with rope handles, full of whatever it is.
static func _crate(model: MeshMaker, good: Good) -> void:
	const BOARD := 0.022
	model.along = Vector3.RIGHT
	for row in 3: # boards round the outside
		var y := CRATE.y * (row + 0.5) / 3.0
		for side: float in [-1.0, 1.0]:
			model.use(Surface.WOOD, Color("9b7c55").darkened(0.05 * ((row + int(side > 0.0)) % 3)))
			model.box(Vector3(0.0, y, side * (CRATE.z - BOARD) * 0.5), Vector3(CRATE.x, CRATE.y / 3.0 - 0.006, BOARD), 0.004)
			model.along = Vector3.BACK
			model.box(Vector3(side * (CRATE.x - BOARD) * 0.5, y, 0.0), Vector3(BOARD, CRATE.y / 3.0 - 0.006, CRATE.z), 0.004)
			model.along = Vector3.RIGHT
	model.use(Surface.WOOD, Color("6f5437"))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			model.box(Vector3(x * (CRATE.x * 0.5 - 0.035), CRATE.y * 0.5, z * (CRATE.z * 0.5 + 0.004)), Vector3(0.07, CRATE.y + 0.02, 0.018), 0.004)
		var loop := PackedVector3Array()
		for i in 9:
			var turn := PI * i / 8.0
			loop.append(Vector3(x * (CRATE.x * 0.5 + 0.045 * sin(turn)), CRATE.y * 0.72 - 0.05 * sin(turn), cos(turn) * 0.085))
		model.use(Surface.ROPE, Buildings.ROPE).tube(loop, Fittings._same(0.014, loop.size()), 7)
		model.use(Surface.WOOD, Color("6f5437"))
	model.along = Vector3.ZERO
	model.use(Surface.PLAIN, Color("2b2118")).box(Vector3(0.0, 0.05, 0.0), Vector3(CRATE.x - 0.05, 0.02, CRATE.z - 0.05), 0.0)
	match good.look:
		Good.Look.BOTTLES:
			model.use(Surface.THATCH, Color("b79a5c")).ball(Vector3(0.0, CRATE.y * 0.62, 0.0), Vector3(CRATE.x * 0.95, 0.16, CRATE.z * 0.95), 14, 0.16)
			var before := model.place
			for i in 6:
				@warning_ignore("integer_division")
				var spot := Vector3((i % 3 - 1) * 0.17, CRATE.y - 0.245, (i / 3 - 0.5) * 0.18)
				model.place = before * Transform3D(Basis.from_euler(Vector3(0.1 * sin(i * 2.0), i * 1.3, 0.12 * cos(i * 3.0))).scaled(Vector3.ONE * 0.68), spot)
				_rum(model)
			model.place = before
		Good.Look.ROLLS:
			for i in 5:
				var above := i > 2
				var z := (i - 3.5) * 0.13 if above else (i - 1) * 0.13
				var color := good.color.lerp([Color("e8c88a"), Color("3f7f92"), good.color, Color("b8455c"), good.color][i], 0.55)
				var y := CRATE.y - 0.02 + (0.105 if above else 0.0)
				model.use(Surface.CLOTH, color).spar(Vector3(-0.24, y, z), Vector3(0.24, y, z), 0.062, 0.062, 14)
				model.use(Surface.CLOTH, color.lightened(0.25)).spar(Vector3(-0.245, y, z), Vector3(0.245, y, z), 0.03, 0.03, 10)
		_:
			var sack := Color("c9b48a")
			for i in 2: # open sacks
				var middle := Vector3((i - 0.5) * 0.26, 0.0, 0.0)
				model.use(Surface.CLOTH, sack.darkened(0.06 * i)).lathe(middle + Vector3.UP * 0.1, PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.126, 0.16), Vector2(0.122, 0.27), Vector2(0.14, 0.3), Vector2(0.128, 0.315), Vector2(0.11, 0.27)]), 18)
				model.use(Surface.DIRT, good.color if i == 0 else good.color.darkened(0.18)).ball(middle + Vector3.UP * 0.37, Vector3(0.235, 0.12, 0.235), 14, 0.08)


static func _rum(model: MeshMaker) -> void:
	model.use(Surface.GEM, Color("5b3217")).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.085, 0.0), Vector2(0.115, 0.02), Vector2(0.12, 0.3), Vector2(0.1, 0.37), Vector2(0.045, 0.45), Vector2(0.04, 0.55), Vector2(0.052, 0.56), Vector2(0.052, 0.59), Vector2(0.0, 0.59)]), 12)
	model.use(Surface.CLOTH, Color("d8c9a0")).lathe(Vector3.UP * 0.12, PackedVector2Array([Vector2(0.118, 0.0), Vector2(0.123, 0.01), Vector2(0.123, 0.15), Vector2(0.118, 0.16)]), 12)
	model.use(Surface.WOOD, Color("a77d4c")).spar(Vector3(0.0, 0.57, 0.0), Vector3(0.0, 0.64, 0.0), 0.034, 0.038, 8)
