@tool
class_name ItemMaker
## Draws everything a person can hold. The hand goes round the origin. Swords and tools point
## up, which is +Y, with the sharp edge facing -Z. Guns point along -Z, with the grip upright.

const Item := Outfit.Item
const STEEL := Color("a8b0b6")
const DARK_IRON := Color("4d5156")
const BRASS := Color("b9903a")
const ASH := Color("9a7850") # the wood, for handles
const WALNUT := Color("5c3a24")
const GRIP_LEATHER := Color("33241a")
const RUST := Color("7d5a42")
const CURSED := Color("58ffb4")

## Where the left hand goes on things that take two, measured from the right hand.
const LEFT_HAND: Dictionary[Item, Vector3] = {
	Item.SHOVEL: Vector3(0.0, 0.52, 0.0),
	Item.BLUNDERBUSS: Vector3(0.0, 0.062, -0.3),
	Item.MUSKET: Vector3(0.0, 0.062, -0.34),
	Item.HELLMOUTH: Vector3(0.0, 0.062, -0.3),
	Item.STORM_GUN: Vector3(0.0, 0.062, -0.3),
	Item.HARPOON_GUN: Vector3(0.0, 0.062, -0.3),
	Item.PIKE: Vector3(0.0, 0.5, 0.0),
	Item.TRIDENT: Vector3(0.0, 0.5, 0.0),
}
## You push these forwards instead of swinging them.
const POLES: Array[Item] = [Item.PIKE, Item.TRIDENT]
## You need both hands to aim these.
const LONG_GUNS: Array[Item] = [Item.BLUNDERBUSS, Item.MUSKET, Item.HELLMOUTH, Item.STORM_GUN, Item.HARPOON_GUN]
## Where a torch burns.
const TORCH_TOP := Vector3(0.0, 0.5, 0.0)
## The end of the barrel.
const MUZZLES: Dictionary[Item, Vector3] = {
	Item.PISTOL: Vector3(0.0, 0.088, -0.36),
	Item.BLUNDERBUSS: Vector3(0.0, 0.085, -0.6),
	Item.TWIN_PISTOL: Vector3(0.0, 0.088, -0.36),
	Item.MUSKET: Vector3(0.0, 0.092, -1.02),
	Item.HELLMOUTH: Vector3(0.0, 0.085, -0.62),
	Item.STORM_GUN: Vector3(0.0, 0.088, -0.7),
	Item.HARPOON_GUN: Vector3(0.0, 0.1, -0.78),
}
## Where a blade's edge starts and ends, for the streak it leaves in the air.
const BLADES: Dictionary[Item, Vector2] = {
	Item.CUTLASS: Vector2(0.25, 0.74), Item.RUSTY_CUTLASS: Vector2(0.25, 0.74), Item.DEAD_MANS_BLADE: Vector2(0.28, 0.9),
	Item.AXE: Vector2(0.4, 0.56), Item.SHOVEL: Vector2(0.85, 1.2), Item.TORCH: Vector2(0.4, 0.55), Item.BONE_CLUB: Vector2(0.3, 0.52),
	Item.FORGE_HAMMER: Vector2(0.4, 0.66), Item.CINDER_CUTLASS: Vector2(0.25, 0.74), Item.TIDECUTTER: Vector2(0.25, 0.8),
}


static func draw(model: MeshMaker, item: Item) -> void:
	match item:
		Item.HAMMER: _hammer(model)
		Item.SHOVEL: _shovel(model)
		Item.LINSTOCK: _linstock(model)
		Item.TORCH: _torch(model)
		Item.CUTLASS: _cutlass(model, STEEL, BRASS)
		Item.RUSTY_CUTLASS: _cutlass(model, RUST, RUST.darkened(0.25), true)
		Item.AXE: _axe(model)
		Item.PISTOL: _pistol(model)
		Item.BLUNDERBUSS: _blunderbuss(model)
		Item.DEAD_MANS_BLADE: _dead_mans_blade(model)
		Item.BONE_CLUB: _bone_club(model)
		Item.BOMB: bomb(model, Vector3(0.0, 0.03, -0.06))
		Item.FORGE_HAMMER: _forge_hammer(model)
		Item.CINDER_CUTLASS:
			_cutlass(model, Color("3a3230"), Color("8a4a24"))
			_embers(model)
		Item.TWIN_PISTOL:
			_pistol(model)
			model.glow = 0.45
			model.use(Surface.PLAIN, Color("ff6a1c"))
			for i in 4: # rings of hot iron round the barrel
				model.spar(Vector3(0.0, 0.088, -0.16 - i * 0.045), Vector3(0.0, 0.088, -0.168 - i * 0.045), 0.0165, 0.0165, 10)
			model.glow = 0.0
		Item.MUSKET: Forged.musket(model)
		Item.PIKE: Forged.pike(model)
		Item.HELLMOUTH: Forged.hellmouth(model)
		Item.TIDECUTTER: Forged.tidecutter(model)
		Item.TRIDENT: Forged.trident(model)
		Item.STORM_GUN: Forged.storm_gun(model)
		Item.HARPOON_GUN: Forged.harpoon_gun(model)
		Item.URCHIN: urchin(model, Vector3(0.0, 0.03, -0.07))


# --- Tools ----------------------------------------------------------------------------

static func _hammer(model: MeshMaker) -> void:
	model.use(Surface.WOOD, ASH).spar(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.27, 0.0), 0.015, 0.013)
	model.use(Surface.IRON, Color("5a5f66")).box(Vector3(0.0, 0.27, 0.0), Vector3(0.05, 0.055, 0.15), 0.008)


## A pole with a slow-burning rope wound round it, for setting off a cannon without standing next to it.
static func _linstock(model: MeshMaker) -> void:
	model.use(Surface.WOOD, WALNUT).tube(PackedVector3Array([Vector3(0.0, -0.3, 0.0), Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.5, 0.0)]), PackedFloat32Array([0.0165, 0.016, 0.013]), 10)
	model.use(Surface.POLISHED, BRASS)
	model.lathe(Vector3(0.0, 0.47, 0.0), PackedVector2Array([Vector2(0.015, 0.0), Vector2(0.021, 0.01), Vector2(0.017, 0.05), Vector2(0.009, 0.1), Vector2(0.0, 0.17)]), 10)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(0.0, 0.53, 0.0), Vector3(side * 0.03, 0.55, 0.0), Vector3(side * 0.042, 0.585, 0.0), Vector3(side * 0.026, 0.62, 0.0)]), PackedFloat32Array([0.006, 0.006, 0.005, 0.003]), 6)
	model.use(Surface.ROPE, Color("a08a66"))
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 34:
		var turn := i * 0.75
		path.append(Vector3(cos(turn) * 0.021, 0.2 + i * 0.0085, sin(turn) * 0.021))
		radii.append(0.0065)
	path.append_array([Vector3(0.03, 0.53, -0.02), Vector3(0.033, 0.6, -0.025), Vector3(0.026, 0.645, -0.02)])
	radii.append_array([0.0065, 0.0065, 0.006])
	model.tube(path, radii, 6)
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ff8a3a")).ball(Vector3(0.025, 0.65, -0.019), Vector3(0.016, 0.026, 0.016), 8)
	model.glow = 0.0


static func _shovel(model: MeshMaker) -> void:
	model.use(Surface.WOOD, ASH)
	model.tube(PackedVector3Array([Vector3(0.0, -0.16, 0.004), Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.84, 0.006)]), PackedFloat32Array([0.0155, 0.0165, 0.017, 0.0175]), 12)
	model.tube(PackedVector3Array([Vector3(-0.058, -0.17, 0.004), Vector3(0.0, -0.172, 0.004), Vector3(0.058, -0.17, 0.004)]), PackedFloat32Array([0.0125, 0.0165, 0.0125]), 10) # the handle across the top
	model.use(Surface.IRON, DARK_IRON)
	model.lathe(Vector3(0.0, 0.76, 0.004), PackedVector2Array([Vector2(0.0205, 0.0), Vector2(0.022, 0.008), Vector2(0.0215, 0.12), Vector2(0.012, 0.16)]), 12)
	# The blade is dished, with a rounded point and a step for your boot.
	var rows: Array[PackedVector3Array] = []
	for at: Vector3 in [Vector3(1.24, 0.012, 0.0), Vector3(1.225, 0.045, 0.002), Vector3(1.18, 0.083, 0.006), Vector3(1.12, 0.1, 0.011), Vector3(1.04, 0.106, 0.016), Vector3(0.96, 0.108, 0.02), Vector3(0.9, 0.106, 0.021), Vector3(0.888, 0.1, 0.02)]:
		var row := PackedVector3Array()
		for i in 9:
			var across := i / 4.0 - 1.0
			row.append(Vector3(across * at.y, at.x - 0.012 * across * across * smoothstep(1.1, 1.24, at.x), 0.012 - at.z * (1.0 - across * across) * 1.3))
		rows.append(row)
	model.use(Surface.IRON, Color("7c8288")).slab(rows, 0.004)
	model.use(Surface.IRON, DARK_IRON)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(0.062 * side, 0.889, 0.006), Vector3(0.09, 0.006, 0.02), 0.002)
		model.ball(Vector3(0.0, 0.8 + 0.03 * side, -0.019), Vector3(0.01, 0.01, 0.008), 7) # rivets


static func _torch(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Color("6d5036"))
	model.tube(PackedVector3Array([Vector3(0.004, -0.17, 0.0), Vector3(0.0, -0.05, 0.002), Vector3(-0.003, 0.12, 0.0), Vector3(0.0, 0.34, 0.0)]), PackedFloat32Array([0.0165, 0.0175, 0.0185, 0.021]), 10)
	model.use(Surface.CLOTH, Color("4a3a2c")) # rags soaked in pitch
	model.grain = 0.4
	var wraps: Array[PackedVector3Array] = []
	for i in 27: # wound round and round, with some lumps
		var up := 1.0 - i / 26.0
		var row := PackedVector3Array()
		for j in 17:
			var turn := TAU * (j % 16) / 16.0
			var wound := fposmod(up * 5.0 + turn / TAU, 1.0)
			var reach := lerpf(0.029, 0.047, up) * smoothstep(-0.12, 0.08, up) + 0.0055 * sin(wound * PI) + 0.002 * sin(turn * 3.0 + up * 9.0)
			row.append(Vector3(sin(turn) * reach, lerpf(0.3, 0.495, up), cos(turn) * reach))
		wraps.append(row)
	model.shell(wraps)
	model.grain = 1.0
	model.glow = 0.6
	model.use(Surface.PLAIN, Color("ff7a22")).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.047, 0.488), Vector2(0.04, 0.51), Vector2(0.0, 0.52)]), 12) # glowing coals
	model.glow = 0.0
	model.use(Surface.IRON, DARK_IRON)
	for i in 4: # an iron cage
		var out := Vector3(cos(i * PI * 0.5 + 0.4), 0.0, sin(i * PI * 0.5 + 0.4))
		model.tube(PackedVector3Array([out * 0.022 + Vector3.UP * 0.27, out * 0.036 + Vector3.UP * 0.315, out * 0.061 + Vector3.UP * 0.46, out * 0.055 + Vector3.UP * 0.55]), PackedFloat32Array([0.004, 0.0045, 0.0045, 0.002]), 6)
	model.lathe(Vector3(0.0, 0.262, 0.0), PackedVector2Array([Vector2(0.021, 0.0), Vector2(0.0255, 0.004), Vector2(0.0255, 0.018), Vector2(0.021, 0.022)]), 14)
	model.lathe(Vector3(0.0, 0.44, 0.0), PackedVector2Array([Vector2(0.058, 0.0), Vector2(0.0635, 0.002), Vector2(0.0635, 0.013), Vector2(0.058, 0.015)]), 18)


# --- Blades ---------------------------------------------------------------------------

## A blade seen from both sides. Each step from the tip down is how high it is, where the back of
## the blade is, where the edge is, and how thick the back is.
static func _blade(model: MeshMaker, steps: Array[Vector4]) -> void:
	model.along = Vector3.UP
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for at in steps:
			var row := PackedVector3Array()
			# There's a groove along the middle, then it slopes down to the edge.
			for across: Vector2 in [Vector2(0.0, 0.5), Vector2(0.1, 0.5), Vector2(0.24, 0.3), Vector2(0.42, 0.33), Vector2(0.62, 0.42), Vector2(1.0, 0.0)]:
				row.append(Vector3(side * at.w * across.y, at.x, lerpf(at.y, at.z, across.x)))
			if side < 0.0:
				row.reverse()
			rows.append(row)
		model.sheet(rows)
	var spine: Array[PackedVector3Array] = []
	for at in steps:
		spine.append(PackedVector3Array([Vector3(-at.w * 0.5, at.x, at.y), Vector3(at.w * 0.5, at.x, at.y)]))
	model.sheet(spine)
	model.along = Vector3.ZERO


static func _cutlass(model: MeshMaker, steel: Color, brass: Color, is_rusty := false) -> void:
	var steps: Array[Vector4] = []
	for i in 13:
		var up := 1.0 - i / 12.0
		var bend := 0.075 * up * up # it curves back towards the tip
		var wide := 0.047 * (1.0 + 0.18 * exp(-pow((up - 0.72) / 0.16, 2.0))) * smoothstep(1.06, 0.86, up)
		var edge := bend - wide * 0.62
		if is_rusty and i in [4, 7, 8]: # chips out of the edge
			edge += 0.01
		steps.append(Vector4(lerpf(0.085, 0.76, up), bend + wide * 0.38 - 0.012 * smoothstep(0.86, 1.0, up), edge, lerpf(0.0075, 0.004, up)))
	model.use(Surface.IRON if is_rusty else Surface.POLISHED, steel)
	_blade(model, steps)
	_grip(model, 0.0, brass, GRIP_LEATHER if not is_rusty else GRIP_LEATHER.darkened(0.2))
	# A guard like half a bowl, which covers the knuckles and narrows down to the pommel.
	model.use(Surface.IRON if is_rusty else Surface.POLISHED, brass)
	var bowl: Array[PackedVector3Array] = []
	for i in 11:
		var down := i / 10.0
		var row := PackedVector3Array()
		var reach := lerpf(0.05, 0.004, down * down * down) + 0.03 * sin(down * PI)
		var wide := lerpf(0.045, 0.007, smoothstep(0.15, 0.85, down))
		for j in 9:
			var across := j / 4.0 - 1.0
			row.append(Vector3(across * wide, lerpf(0.082, -0.089, down), -reach * (1.0 - 0.42 * across * across * smoothstep(0.012, 0.045, wide))))
		bowl.append(row)
	model.slab(bowl, 0.003)
	model.box(Vector3(0.0, 0.082, 0.004), Vector3(0.052, 0.007, 0.105), 0.003)
	model.tube(PackedVector3Array([Vector3(0.0, 0.082, 0.05), Vector3(0.0, 0.09, 0.072), Vector3(0.0, 0.083, 0.083)]), PackedFloat32Array([0.0055, 0.006, 0.0075]), 8)


static func _grip(model: MeshMaker, tilt: float, metal: Color, leather: Color, long := 0.075) -> void:
	model.use(Surface.LEATHER, leather)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 19: # leather wound round and round
		var up := i / 18.0
		path.append(Vector3(0.0, lerpf(-long, 0.08, up), tilt * (1.0 - up)))
		radii.append((0.0135 + 0.0025 * sin(up * PI)) * (1.0 if i % 2 else 0.93))
	model.tube(path, radii, 10)
	model.use(Surface.POLISHED, metal)
	model.ball(Vector3(0.0, -long - 0.012, tilt), Vector3(0.036, 0.03, 0.036), 10)


static func _axe(model: MeshMaker) -> void:
	model.use(Surface.WOOD, ASH.darkened(0.12))
	model.tube(PackedVector3Array([Vector3(0.0, -0.24, 0.018), Vector3(0.0, -0.21, 0.012), Vector3(0.0, -0.1, -0.002), Vector3(0.0, 0.12, -0.004), Vector3(0.0, 0.36, 0.003), Vector3(0.0, 0.55, 0.0)]), PackedFloat32Array([0.019, 0.0205, 0.0165, 0.016, 0.0165, 0.015]), 10)
	model.use(Surface.LEATHER, GRIP_LEATHER)
	for y: float in [-0.055, -0.03, -0.005, 0.02, 0.045]:
		model.lathe(Vector3(0.0, y, -0.003), PackedVector2Array([Vector2(0.017, 0.0), Vector2(0.0195, 0.006), Vector2(0.0195, 0.016), Vector2(0.017, 0.022)]), 10)
	model.use(Surface.IRON, DARK_IRON)
	model.box(Vector3(0.0, 0.475, 0.0), Vector3(0.037, 0.085, 0.052), 0.007)
	model.tube(PackedVector3Array([Vector3(0.0, 0.475, 0.02), Vector3(0.0, 0.478, 0.08), Vector3(0.0, 0.468, 0.135)]), PackedFloat32Array([0.016, 0.0115, 0.001]), 8) # the spike
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 9: # fans out towards the edge
			var up := 1.0 - i / 4.0
			var row := PackedVector3Array()
			for step: Vector2 in [Vector2(0.0, 1.0), Vector2(0.3, 0.72), Vector2(0.62, 0.45), Vector2(0.84, 0.3), Vector2(1.0, 0.0)]:
				var high := lerpf(0.036, 0.098, pow(step.x, 1.5))
				var low := lerpf(0.036, 0.125, pow(step.x, 1.7))
				row.append(Vector3(side * 0.0165 * step.y, 0.475 + (up * high if up > 0.0 else up * low), -0.022 - 0.125 * step.x + 0.028 * up * up * step.x))
			if side < 0.0:
				row.reverse()
			rows.append(row)
		model.use(Surface.IRON, Color("8b9298")).sheet(rows)


## A long black blade with something burning inside it.
static func _dead_mans_blade(model: MeshMaker) -> void:
	var steps: Array[Vector4] = []
	for i in 17:
		var up := 1.0 - i / 16.0
		var bend := 0.11 * up * up - 0.02 * up
		var wide := 0.052 * (1.0 + 0.3 * exp(-pow((up - 0.8) / 0.12, 2.0))) * smoothstep(1.05, 0.88, up)
		steps.append(Vector4(lerpf(0.09, 0.93, up), bend + wide * 0.4, bend - wide * 0.6 + (0.006 if i % 4 == 2 else 0.0), lerpf(0.009, 0.004, up)))
	model.use(Surface.POLISHED, Color("4a5157"))
	_blade(model, steps)
	model.glow = 1.0
	model.use(Surface.PLAIN, CURSED)
	for i in 11: # letters nobody can read
		var up := 0.16 + i * 0.062
		var bend := 0.11 * up * up - 0.02 * up
		for side: float in [-1.0, 1.0]:
			model.place = model.place * Transform3D(Basis.IDENTITY, Vector3(side * 0.0032, lerpf(0.09, 0.93, up), bend + 0.004))
			model.box(Vector3.ZERO, Vector3(0.0016, 0.022, 0.0035), 0.0005)
			model.box(Vector3(0.0, 0.006 * (i % 3 - 1), -0.004), Vector3(0.0016, 0.0035, 0.011), 0.0005)
			model.place = model.place * Transform3D(Basis.IDENTITY, -Vector3(side * 0.0032, lerpf(0.09, 0.93, up), bend + 0.004))
	model.glow = 0.0
	_grip(model, 0.012, Color("3a3d40"), Color("1b1413"), 0.085)
	# The guard is a pair of bony hands, and a skull bites the blade.
	model.use(Surface.BONE, Bones.OLD_BONE)
	for side: float in [-1.0, 1.0]:
		for finger in 3:
			var root := Vector3(0.008 * (finger - 1), 0.082, 0.014 * side)
			model.tube(PackedVector3Array([root, root + Vector3(0.004 * (finger - 1), 0.012, 0.036 * side), root + Vector3(0.006 * (finger - 1), 0.004, 0.066 * side), root + Vector3(0.006 * (finger - 1), -0.02, 0.078 * side)]), PackedFloat32Array([0.0072, 0.006, 0.0064, 0.003]), 6)
	var before := model.place
	for side: float in [-1.0, 1.0]:
		model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(0.0, 0.098, 0.0))
		Bones.skull(model, 0.05, Bones.BONE, 0.45)
		Bones.eyes(model, 0.05, CURSED)
	model.place = before


static func _bone_club(model: MeshMaker) -> void:
	Bones.long_bone(model, Vector3(0.0, -0.16, 0.0), Vector3(0.0, 0.52, 0.0), 0.02, Bones.OLD_BONE)
	model.use(Surface.IRON, RUST)
	for i in 5: # nails
		var out := Vector3(cos(i * 2.4), 0.12, sin(i * 2.4)).normalized()
		var root := Vector3(0.0, 0.38 + i * 0.026, 0.0)
		model.spar(root, root + out * 0.062, 0.0045, 0.0008, 5)


## An iron ball full of powder, with its fuse lit.
static func bomb(model: MeshMaker, middle: Vector3, size := 1.0) -> void:
	model.use(Surface.IRON, Color("2b2c2e")).ball(middle, Vector3.ONE * 0.2 * size, 16)
	model.spar(middle + Vector3.UP * 0.085 * size, middle + Vector3.UP * 0.125 * size, 0.032 * size, 0.03 * size, 10)
	model.use(Surface.ROPE, Color("8d7a52"))
	model.tube(PackedVector3Array([middle + Vector3(0.0, 0.12, 0.0) * size, middle + Vector3(0.01, 0.16, 0.0) * size, middle + Vector3(0.035, 0.19, 0.0) * size]), PackedFloat32Array([0.008, 0.008, 0.007]), 6)
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ffd27a")).ball(middle + Vector3(0.037, 0.195, 0.0) * size, Vector3.ONE * 0.03 * size, 6)
	model.glow = 0.0


## A sea urchin that somebody has stuffed with something nasty. It works just like a bomb.
static func urchin(model: MeshMaker, middle: Vector3, size := 1.0) -> void:
	model.use(Surface.HORN, Color("3a1f3f")).ball(middle, Vector3(0.17, 0.145, 0.17) * size, 14)
	for i in 64: # spread evenly over a ball
		var up := 1.0 - (i + 0.5) / 32.0
		var turn := i * 2.39996
		var out := Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
		model.use(Surface.HORN, Color("4d2a58").lightened(0.1 * (i % 3)))
		model.spar(middle + out * 0.06 * size, middle + out * (0.155 + 0.03 * (i % 3)) * size, 0.0075 * size, 0.001, 4)
	model.glow = 0.8
	model.use(Surface.PLAIN, Color("ff7ad0"))
	for i in 10:
		var up := 1.0 - (i + 0.5) / 5.0
		var out := Vector3(cos(i * 2.4) * sqrt(1.0 - up * up), up, sin(i * 2.4) * sqrt(1.0 - up * up))
		model.ball(middle + out * Vector3(0.083, 0.071, 0.083) * size, Vector3.ONE * 0.02 * size, 5)
	model.glow = 0.0


## A block of iron from the forge, still hot, on an axe's handle.
static func _forge_hammer(model: MeshMaker) -> void:
	model.use(Surface.WOOD, WALNUT)
	model.tube(PackedVector3Array([Vector3(0.0, -0.24, 0.018), Vector3(0.0, -0.21, 0.012), Vector3(0.0, -0.1, -0.002), Vector3(0.0, 0.12, -0.004), Vector3(0.0, 0.36, 0.003), Vector3(0.0, 0.6, 0.0)]), PackedFloat32Array([0.019, 0.0205, 0.0165, 0.016, 0.0165, 0.018]), 10)
	model.use(Surface.LEATHER, GRIP_LEATHER)
	for y: float in [-0.055, -0.03, -0.005, 0.02, 0.045]:
		model.lathe(Vector3(0.0, y, -0.003), PackedVector2Array([Vector2(0.017, 0.0), Vector2(0.0195, 0.006), Vector2(0.0195, 0.016), Vector2(0.017, 0.022)]), 10)
	model.use(Surface.IRON, Color("37393c")).box(Vector3(0.0, 0.54, -0.01), Vector3(0.115, 0.13, 0.25), 0.016)
	for z: float in [-0.13, 0.11]:
		model.box(Vector3(0.0, 0.54, z), Vector3(0.135, 0.15, 0.045), 0.012)
	model.use(Surface.IRON, BRASS.darkened(0.3)).box(Vector3(0.0, 0.612, -0.01), Vector3(0.05, 0.03, 0.06), 0.008)
	model.glow = 0.3
	model.use(Surface.IRON, Color("ff5a1c"))
	model.box(Vector3(0.0, 0.54, -0.155), Vector3(0.104, 0.119, 0.012), 0.005) # the face that does the hitting
	model.glow = 0.5
	model.use(Surface.IRON, Color("ff9440"))
	model.box(Vector3(0.0, 0.54, -0.158), Vector3(0.066, 0.077, 0.01), 0.005) # it's hottest in the middle
	model.use(Surface.PLAIN, Color("ff7a24"))
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.058, 0.54, -0.01), Vector3(0.004, 0.012, 0.15), 0.001)
		for i in 3:
			model.box(Vector3(side * 0.058, 0.54, -0.055 + i * 0.045), Vector3(0.004, 0.06, 0.009), 0.001)
	model.glow = 0.0


## Cracks of fire along a cutlass.
static func _embers(model: MeshMaker) -> void:
	model.glow = 0.5
	model.use(Surface.PLAIN, Color("ff6a1c"))
	for i in 12:
		var up := 0.12 + i * 0.05
		var bend := 0.085 * pow((up - 0.05) / 0.7, 2.0)
		for side: float in [-1.0, 1.0]:
			model.spar(Vector3(side * 0.0036, up, bend + 0.004 - 0.008 * (i % 2)), Vector3(side * 0.0034, up + 0.05, bend + 0.012 - 0.008 * ((i + 1) % 2)), 0.0016, 0.0016, 4)
	model.glow = 0.0


# --- Guns -----------------------------------------------------------------------------

## A wooden stock along a path. Each step is how far back it is, how high, and half its width
## and height.
static func _stock(model: MeshMaker, steps: Array[Vector4]) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in steps.size():
		var at := steps[i]
		var ahead := steps[mini(i + 1, steps.size() - 1)] - steps[maxi(i - 1, 0)]
		var way := Vector3(0.0, ahead.y, ahead.x).normalized()
		var up := way.cross(Vector3.RIGHT)
		var row := PackedVector3Array()
		for j in 15:
			var turn := TAU * (j % 14) / 14.0
			row.append(Vector3(0.0, at.y, at.x) + Vector3.RIGHT * sin(turn) * at.z + up * cos(turn) * at.w)
		rows.append(row)
	model.along = Vector3.UP
	model.grain = 0.45
	model.shell(rows)
	model.grain = 1.0
	model.along = Vector3.ZERO


## The flint, the steel it strikes and the little pan of powder, on the right side.
static func _lock(model: MeshMaker, middle: Vector3, size: float) -> void:
	model.use(Surface.IRON, Color("6d7379"))
	model.box(middle, Vector3(0.006, 0.026, 0.1) * size, 0.002)
	model.tube(PackedVector3Array([middle + Vector3(0.006, 0.002, 0.02) * size, middle + Vector3(0.008, 0.014, 0.026) * size, middle + Vector3(0.009, 0.026, 0.035) * size, middle + Vector3(0.009, 0.036, 0.041) * size, middle + Vector3(0.009, 0.045, 0.038) * size, middle + Vector3(0.009, 0.049, 0.029) * size]), PackedFloat32Array([0.0078 * size, 0.0062 * size, 0.0052 * size, 0.0052 * size, 0.006 * size, 0.0066 * size]), 8)
	model.box(middle + Vector3(0.009, 0.049, 0.02) * size, Vector3(0.012, 0.006, 0.015) * size, 0.001) # the flint
	model.tube(PackedVector3Array([middle + Vector3(0.007, 0.01, -0.03) * size, middle + Vector3(0.008, 0.017, -0.017) * size, middle + Vector3(0.008, 0.031, -0.012) * size, middle + Vector3(0.008, 0.044, -0.015) * size]), PackedFloat32Array([0.0045 * size, 0.0062 * size, 0.0062 * size, 0.0045 * size]), 7)
	model.use(Surface.POLISHED, BRASS).ball(middle + Vector3(0.01, 0.009, -0.013) * size, Vector3(0.016, 0.009, 0.022) * size, 9)


static func _trigger(model: MeshMaker, z: float, size: float) -> void:
	model.use(Surface.POLISHED, BRASS)
	model.tube(PackedVector3Array([Vector3(0.0, 0.046, z - 0.055 * size), Vector3(0.0, 0.026, z - 0.045 * size), Vector3(0.0, 0.012, z - 0.02 * size), Vector3(0.0, 0.016, z + 0.006 * size)]), PackedFloat32Array([0.0032, 0.0035, 0.0035, 0.003]), 6)
	model.use(Surface.IRON, DARK_IRON)
	model.tube(PackedVector3Array([Vector3(0.0, 0.048, z - 0.02 * size), Vector3(0.0, 0.032, z - 0.024 * size), Vector3(0.0, 0.02, z - 0.03 * size)]), PackedFloat32Array([0.003, 0.003, 0.002]), 6)


static func _pistol(model: MeshMaker) -> void:
	model.use(Surface.WOOD, WALNUT)
	_stock(model, [Vector4(-0.3, 0.073, 0.008, 0.007), Vector4(-0.28, 0.07, 0.0145, 0.014), Vector4(-0.16, 0.066, 0.0155, 0.017), Vector4(-0.06, 0.06, 0.017, 0.021), Vector4(-0.005, 0.047, 0.0175, 0.023), Vector4(0.028, 0.015, 0.0165, 0.021), Vector4(0.042, -0.03, 0.0165, 0.0195), Vector4(0.056, -0.075, 0.0175, 0.021), Vector4(0.062, -0.094, 0.013, 0.016)])
	model.use(Surface.POLISHED, BRASS).ball(Vector3(0.0, -0.098, 0.063), Vector3(0.044, 0.032, 0.05), 10)
	var barrel := PackedVector3Array([Vector3(0.0, 0.082, -0.02), Vector3(0.0, 0.084, -0.12), Vector3(0.0, 0.087, -0.3), Vector3(0.0, 0.088, -0.345), Vector3(0.0, 0.088, -0.36), Vector3(0.0, 0.088, -0.36), Vector3(0.0, 0.088, -0.3)])
	model.use(Surface.POLISHED, Color("7f868c")).tube(barrel, PackedFloat32Array([0.0155, 0.014, 0.012, 0.0122, 0.0145, 0.0085, 0.008]), 12, false)
	model.use(Surface.POLISHED, BRASS)
	for z: float in [-0.265, -0.13]:
		model.tube(PackedVector3Array([Vector3(0.0, 0.078, z), Vector3(0.0, 0.078, z - 0.014)]), PackedFloat32Array([0.0195, 0.0195]), 12)
	model.use(Surface.WOOD, ASH).spar(Vector3(0.0, 0.052, -0.09), Vector3(0.0, 0.058, -0.33), 0.0042, 0.005, 7) # the ramrod
	_lock(model, Vector3(0.0185, 0.062, -0.045), 0.85)
	_trigger(model, -0.012, 0.95)


static func _blunderbuss(model: MeshMaker) -> void:
	model.use(Surface.WOOD, WALNUT.lightened(0.06))
	_stock(model, [Vector4(-0.46, 0.066, 0.009, 0.008), Vector4(-0.44, 0.063, 0.019, 0.017), Vector4(-0.28, 0.058, 0.021, 0.022), Vector4(-0.12, 0.052, 0.022, 0.026), Vector4(-0.05, 0.042, 0.021, 0.027), Vector4(0.0, 0.016, 0.0165, 0.021), Vector4(0.05, -0.008, 0.017, 0.024), Vector4(0.12, -0.024, 0.02, 0.036), Vector4(0.2, -0.038, 0.022, 0.05), Vector4(0.3, -0.052, 0.023, 0.061), Vector4(0.312, -0.054, 0.017, 0.052)])
	model.use(Surface.POLISHED, BRASS).box(Vector3(0.0, -0.053, 0.314), Vector3(0.04, 0.115, 0.007), 0.003)
	# The mouth flares out like a trumpet.
	var barrel := PackedVector3Array([Vector3(0.0, 0.08, -0.03), Vector3(0.0, 0.082, -0.2), Vector3(0.0, 0.083, -0.38), Vector3(0.0, 0.084, -0.48), Vector3(0.0, 0.085, -0.55), Vector3(0.0, 0.085, -0.592), Vector3(0.0, 0.085, -0.6), Vector3(0.0, 0.085, -0.6), Vector3(0.0, 0.085, -0.55), Vector3(0.0, 0.084, -0.45)])
	model.use(Surface.POLISHED, Color("a98648")).tube(barrel, PackedFloat32Array([0.022, 0.0195, 0.0185, 0.0215, 0.03, 0.043, 0.046, 0.037, 0.024, 0.013]), 16, false)
	model.use(Surface.IRON, DARK_IRON)
	for z: float in [-0.4, -0.2]:
		model.tube(PackedVector3Array([Vector3(0.0, 0.074, z), Vector3(0.0, 0.074, z - 0.016)]), PackedFloat32Array([0.0285, 0.0285]), 12)
	model.use(Surface.WOOD, ASH).spar(Vector3(0.0, 0.034, -0.14), Vector3(0.0, 0.046, -0.5), 0.005, 0.006, 7)
	_lock(model, Vector3(0.0235, 0.058, -0.05), 1.0)
	_trigger(model, -0.012, 1.0)
