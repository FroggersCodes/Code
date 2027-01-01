@tool
class_name Forged
## Draws the weapons that you can only get from an anvil. They're held like the ones in ItemMaker.

const CORAL := Color("d8604e")
const DEEP := Color("2c3d44") # steel that's been at the bottom of the sea
const SILVER := Color("b9cbd2")
const TIDE := Color("54e6d8") # what glows down there
const CINDER := Color("37312f")
const EMBER := Color("ff6a1c")
const WALNUT := ItemMaker.WALNUT
const BRASS := ItemMaker.BRASS
const DARK_IRON := ItemMaker.DARK_IRON

# How far back it is, how high, and half its width and height.
const SHOULDER: Array[Vector4] = [Vector4(-0.05, 0.042, 0.021, 0.027), Vector4(0.0, 0.016, 0.0165, 0.021), Vector4(0.05, -0.008, 0.017, 0.024),
		Vector4(0.12, -0.024, 0.02, 0.036), Vector4(0.2, -0.038, 0.022, 0.05), Vector4(0.3, -0.052, 0.023, 0.061), Vector4(0.312, -0.054, 0.017, 0.052)]


## Wood from the front of the barrel all the way to your shoulder. `front` is where it starts.
static func _long_stock(model: MeshMaker, front: float, slim := 1.0) -> void:
	var steps: Array[Vector4] = [Vector4(front, 0.07, 0.008, 0.007), Vector4(front + 0.02, 0.066, 0.0165 * slim, 0.0155 * slim),
			Vector4(-0.3, 0.06, 0.0205 * slim, 0.021 * slim), Vector4(-0.12, 0.052, 0.0215, 0.026)]
	steps.append_array(SHOULDER)
	ItemMaker._stock(model, steps)
	model.use(Surface.POLISHED, BRASS).box(Vector3(0.0, -0.053, 0.314), Vector3(0.04, 0.115, 0.007), 0.003)


## A tube with a hole in the end. Each step is how far forward it is and how thick.
static func _barrel(model: MeshMaker, steps: Array[Vector2], hole: float, high := 0.084, sides := 14) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step in steps:
		path.append(Vector3(0.0, high, -step.x))
		radii.append(step.y)
	var tip := steps[-1].x
	for back: Vector2 in [Vector2(0.0, hole), Vector2(0.06, hole * 0.8), Vector2(0.14, hole * 0.45)]:
		path.append(Vector3(0.0, high, -tip + back.x))
		radii.append(back.y)
	model.tube(path, radii, sides, false)


static func _bands(model: MeshMaker, places: Array[float], thick: float, high := 0.074) -> void:
	for z in places:
		model.tube(PackedVector3Array([Vector3(0.0, high, z), Vector3(0.0, high, z - 0.018)]), PackedFloat32Array([thick, thick]), 12)


## As long as you are tall, nearly, and it hits what you point it at.
static func musket(model: MeshMaker) -> void:
	model.use(Surface.WOOD, WALNUT.lightened(0.03))
	_long_stock(model, -0.92, 0.92)
	model.use(Surface.POLISHED, Color("828a91"))
	_barrel(model, [Vector2(0.03, 0.019), Vector2(0.2, 0.0175), Vector2(0.6, 0.0145), Vector2(0.99, 0.0132), Vector2(1.0, 0.0152), Vector2(1.02, 0.0152)], 0.0088, 0.088)
	model.use(Surface.POLISHED, BRASS)
	_bands(model, [-0.84, -0.56, -0.24], 0.0228, 0.078)
	model.box(Vector3(0.0, 0.104, -0.99), Vector3(0.004, 0.012, 0.016), 0.001) # sights
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.006, 0.109, -0.12), Vector3(0.004, 0.012, 0.01), 0.001)
	model.box(Vector3(0.0225, -0.032, 0.2), Vector3(0.003, 0.03, 0.07), 0.001) # a plate with your mark on it
	model.use(Surface.WOOD, ItemMaker.ASH).spar(Vector3(0.0, 0.038, -0.16), Vector3(0.0, 0.053, -0.97), 0.0046, 0.0055, 7)
	ItemMaker._lock(model, Vector3(0.0235, 0.06, -0.05), 1.0)
	ItemMaker._trigger(model, -0.012, 1.0)
	model.use(Surface.LEATHER, ItemMaker.GRIP_LEATHER) # its strap
	model.tube(PackedVector3Array([Vector3(0.0, 0.042, -0.56), Vector3(0.0, -0.02, -0.34), Vector3(0.0, -0.05, -0.12), Vector3(0.0, -0.085, 0.1), Vector3(0.0, -0.095, 0.2)]), PackedFloat32Array([0.004, 0.0055, 0.006, 0.0055, 0.004]), 6)


static func _shaft(model: MeshMaker, color: Color, top: float, foot := -0.72) -> void:
	model.use(Surface.WOOD, color)
	model.tube(PackedVector3Array([Vector3(0.0, foot, 0.0), Vector3(0.0, -0.2, 0.001), Vector3(0.0, 0.5, 0.0), Vector3(0.0, top, 0.0)]), PackedFloat32Array([0.016, 0.0168, 0.0168, 0.0145]), 12)


static func pike(model: MeshMaker) -> void:
	_shaft(model, ItemMaker.ASH, 1.12)
	model.use(Surface.IRON, DARK_IRON)
	model.lathe(Vector3(0.0, 1.02, 0.0), PackedVector2Array([Vector2(0.0165, 0.0), Vector2(0.0205, 0.006), Vector2(0.021, 0.1), Vector2(0.0145, 0.16), Vector2(0.01, 0.2)]), 12)
	for side: float in [-1.0, 1.0]: # strips of iron down the sides, so nobody can chop the end off
		model.box(Vector3(side * 0.0165, 0.86, 0.0), Vector3(0.004, 0.34, 0.013), 0.001)
		for i in 3:
			model.ball(Vector3(side * 0.0195, 0.74 + i * 0.11, 0.0), Vector3(0.005, 0.009, 0.009), 6)
	var point: Array[Vector4] = []
	for i in 9: # a leaf of steel
		var up := 1.0 - i / 8.0
		var wide := 0.034 * sin(PI * pow(1.0 - up * 0.98, 0.72)) + 0.004
		point.append(Vector4(lerpf(1.2, 1.5, up), wide, -wide, lerpf(0.014, 0.003, up)))
	_leaf(model, Color("a9b1b7"), point)
	model.use(Surface.IRON, DARK_IRON) # a hook for pulling boats closer
	model.tube(PackedVector3Array([Vector3(0.0, 1.13, 0.01), Vector3(0.0, 1.15, 0.05), Vector3(0.0, 1.13, 0.085), Vector3(0.0, 1.08, 0.095)]), PackedFloat32Array([0.0095, 0.0085, 0.006, 0.0015]), 7)
	model.use(Surface.IRON, DARK_IRON).lathe(Vector3(0.0, -0.76, 0.0), PackedVector2Array([Vector2(0.003, 0.0), Vector2(0.014, 0.03), Vector2(0.0185, 0.05), Vector2(0.018, 0.11)]), 10)
	model.use(Surface.LEATHER, ItemMaker.GRIP_LEATHER)
	for y: float in [-0.055, -0.03, -0.005, 0.02, 0.045]:
		model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(0.0165, 0.0), Vector2(0.0185, 0.006), Vector2(0.0185, 0.016), Vector2(0.0165, 0.022)]), 10)


## A blade with two edges and a ridge down the middle. Each step is how high, one edge, the other edge and how thick.
static func _leaf(model: MeshMaker, color: Color, steps: Array[Vector4], surface := Surface.POLISHED) -> void:
	model.use(surface, color)
	model.along = Vector3.UP
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for at in steps:
			var row := PackedVector3Array()
			for across: Vector2 in [Vector2(0.0, 0.0), Vector2(0.28, 0.24), Vector2(0.5, 0.5), Vector2(0.72, 0.24), Vector2(1.0, 0.0)]:
				row.append(Vector3(side * at.w * across.y, at.x, lerpf(at.y, at.z, across.x)))
			if side < 0.0:
				row.reverse()
			rows.append(row)
		model.sheet(rows)
	model.along = Vector3.ZERO


## Its mouth is a skull's, and there's something burning at the back of its throat.
static func hellmouth(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Color("3a2620"))
	_long_stock(model, -0.44)
	model.use(Surface.IRON, CINDER)
	_barrel(model, [Vector2(0.03, 0.024), Vector2(0.2, 0.022), Vector2(0.38, 0.021), Vector2(0.47, 0.025), Vector2(0.54, 0.036), Vector2(0.6, 0.053), Vector2(0.62, 0.056)], 0.044, 0.085, 18)
	model.use(Surface.IRON, CINDER.lightened(0.14))
	_bands(model, [-0.38, -0.2], 0.031)
	for i in 10: # teeth
		var turn := TAU * i / 10.0
		var out := Vector3(sin(turn), cos(turn), 0.0)
		model.spar(Vector3(0.0, 0.085, -0.612) + out * 0.05, Vector3(0.0, 0.085, -0.655) + out * 0.046, 0.0075, 0.001, 6)
	model.glow = 0.55
	model.use(Surface.PLAIN, EMBER)
	model.ball(Vector3(0.0, 0.085, -0.54), Vector3(0.055, 0.055, 0.05), 10)
	for i in 9: # cracks along the barrel
		var turn := i * 2.4
		var z := -0.1 - i * 0.042
		var thick := 0.0228 + 0.03 * smoothstep(0.42, 0.6, -z)
		var out := Vector3(sin(turn), cos(turn), 0.0)
		model.spar(Vector3(0.0, 0.085, z) + out * thick, Vector3(0.0, 0.085, z - 0.055) + out.rotated(Vector3.BACK, 0.35) * (thick + 0.001), 0.0022, 0.0022, 4)
	model.glow = 0.0
	var before := model.place # a skull looks back at you over the lock
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.108, -0.245))
	Bones.skull(model, 0.05, Bones.OLD_BONE, 0.45)
	Bones.eyes(model, 0.05, EMBER)
	model.place = before
	ItemMaker._lock(model, Vector3(0.0235, 0.058, -0.05), 1.0)
	ItemMaker._trigger(model, -0.012, 1.0)


## Coral that's grown over something. It goes from one point to another and sprouts little branches.
static func _coral(model: MeshMaker, from: Vector3, to: Vector3, thick: float, sprouts: int, color := CORAL) -> void:
	var way := (to - from).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.UP).normalized()
	model.use(Surface.BONE, color)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 7:
		var on := i / 6.0
		path.append(from.lerp(to, on) + side.rotated(way, on * 5.0) * thick * 0.5)
		radii.append(thick * (1.0 - 0.5 * on) * (1.15 if i % 2 else 0.9))
	model.tube(path, radii, 7)
	for i in sprouts:
		var on := (i + 0.5) / sprouts
		var out := side.rotated(way, i * 2.4)
		var root := from.lerp(to, on)
		var tip := root + (out + way * 0.55).normalized() * thick * (3.4 - on)
		model.tube(PackedVector3Array([root, root.lerp(tip, 0.55) + way * thick * 0.35, tip + way * thick * 0.5]), PackedFloat32Array([thick * 0.62, thick * 0.5, thick * 0.42]), 6)
		model.ball(tip + way * thick * 0.5, Vector3.ONE * thick * 1.15, 6)


## A cutlass that's been down there long enough for the reef to move in.
static func tidecutter(model: MeshMaker) -> void:
	var steps: Array[Vector4] = []
	for i in 17:
		var up := 1.0 - i / 16.0
		var bend := 0.085 * up * up
		var wide := 0.046 * (1.0 + 0.22 * exp(-pow((up - 0.76) / 0.15, 2.0))) * smoothstep(1.05, 0.87, up)
		var wave := 0.0035 * sin(up * 26.0) * smoothstep(0.0, 0.15, up) # the edge ripples like water
		steps.append(Vector4(lerpf(0.085, 0.82, up), bend + wide * 0.38, bend - wide * 0.62 + wave, lerpf(0.0078, 0.004, up)))
	model.use(Surface.POLISHED, Color("8fb9c0"))
	ItemMaker._blade(model, steps)
	model.glow = 0.5
	model.use(Surface.PLAIN, TIDE)
	for i in 14: # light runs along it in waves
		var up := 0.06 + i * 0.062
		var bend := 0.085 * up * up
		for side: float in [-1.0, 1.0]:
			model.spar(Vector3(side * 0.0038, lerpf(0.085, 0.82, up), bend + 0.005 * sin(i * 1.9)), Vector3(side * 0.0036, lerpf(0.085, 0.82, up + 0.062), 0.085 * pow(up + 0.062, 2.0) + 0.005 * sin((i + 1) * 1.9)), 0.0014, 0.0014, 4)
	model.glow = 0.0
	ItemMaker._grip(model, 0.0, SILVER, Color("23343a"))
	# The guard is coral, curling round your knuckles.
	_coral(model, Vector3(0.0, 0.082, 0.045), Vector3(0.0, 0.082, -0.06), 0.0085, 5)
	model.use(Surface.BONE, CORAL)
	for side: float in [-1.0, 0.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(side * 0.012, 0.08, -0.05), Vector3(side * 0.024, 0.045, -0.072), Vector3(side * 0.024, -0.01, -0.075), Vector3(side * 0.015, -0.055, -0.056), Vector3(side * 0.004, -0.083, -0.018)]), PackedFloat32Array([0.0068, 0.0062, 0.0058, 0.005, 0.0042]), 7)
	for i in 5:
		model.ball(Vector3(0.024 * (i % 3 - 1), 0.055 - i * 0.026, -0.079), Vector3(0.011, 0.011, 0.011), 6)
	model.use(Surface.GEM, Color("eafcff")).ball(Vector3(0.0, -0.096, 0.0), Vector3(0.034, 0.034, 0.034), 12)


static func trident(model: MeshMaker) -> void:
	_shaft(model, Color("3d4a4a"), 0.98)
	_coral(model, Vector3(0.004, 0.62, 0.02), Vector3(-0.004, 0.94, 0.019), 0.0125, 6)
	_coral(model, Vector3(-0.012, 0.72, -0.019), Vector3(0.0, 0.9, -0.02), 0.0095, 4)
	_coral(model, Vector3(0.0, -0.32, -0.019), Vector3(0.0, -0.66, -0.018), 0.01, 5)
	model.use(Surface.POLISHED, SILVER.darkened(0.12))
	model.lathe(Vector3(0.0, 0.93, 0.0), PackedVector2Array([Vector2(0.0155, 0.0), Vector2(0.022, 0.008), Vector2(0.024, 0.035), Vector2(0.0185, 0.05), Vector2(0.021, 0.085), Vector2(0.027, 0.11), Vector2(0.014, 0.14)]), 14)
	for side: float in [-1.0, 1.0]: # the outside prongs, which curl out and then up
		model.tube(PackedVector3Array([Vector3(0.0, 1.035, side * 0.012), Vector3(0.0, 1.03, side * 0.06), Vector3(0.0, 1.06, side * 0.1), Vector3(0.0, 1.13, side * 0.112), Vector3(0.0, 1.22, side * 0.104)]), PackedFloat32Array([0.0125, 0.012, 0.011, 0.01, 0.0085]), 9)
		_prong(model, Vector3(0.0, 1.2, side * 0.105), 0.16)
	model.spar(Vector3(0.0, 1.05, 0.0), Vector3(0.0, 1.26, 0.0), 0.0125, 0.0095, 9)
	_prong(model, Vector3(0.0, 1.24, 0.0), 0.2)
	model.glow = 0.45
	model.use(Surface.GEM, TIDE).ball(Vector3(0.0, 1.0, 0.0), Vector3(0.05, 0.05, 0.05), 12)
	model.glow = 0.0
	model.use(Surface.POLISHED, SILVER.darkened(0.25)).lathe(Vector3(0.0, -0.76, 0.0), PackedVector2Array([Vector2(0.002, 0.0), Vector2(0.015, 0.035), Vector2(0.019, 0.055), Vector2(0.018, 0.1)]), 10)
	model.use(Surface.LEATHER, Color("23343a"))
	for y: float in [-0.055, -0.03, -0.005, 0.02, 0.045]:
		model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(0.0165, 0.0), Vector2(0.0185, 0.006), Vector2(0.0185, 0.016), Vector2(0.0165, 0.022)]), 10)


## The end of a prong, with a barb on each side.
static func _prong(model: MeshMaker, foot: Vector3, high: float) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, foot)
	_leaf(model, Color("a9cdd2"), [Vector4(high, 0.0, 0.0, 0.002), Vector4(high * 0.6, 0.013, -0.013, 0.009), Vector4(high * 0.3, 0.025, -0.025, 0.011), Vector4(high * 0.34, 0.011, -0.011, 0.013), Vector4(0.0, 0.0085, -0.0085, 0.015)])
	model.place = before


## The bow's whalebone, the line's spun from kelp, and the light on its nose is off the thing that used to live down there.
static func harpoon_gun(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Color("3b4540"))
	_long_stock(model, -0.46)
	model.use(Surface.IRON, DEEP.lightened(0.08))
	model.box(Vector3(0.0, 0.078, -0.28), Vector3(0.03, 0.02, 0.42), 0.005) # the groove it lies in
	model.box(Vector3(0.0, 0.078, -0.46), Vector3(0.05, 0.04, 0.05), 0.008)
	for side: float in [-1.0, 1.0]: # the bow, pulled back
		var limb := PackedVector3Array([Vector3(0.0, 0.082, -0.47), Vector3(side * 0.1, 0.084, -0.475), Vector3(side * 0.19, 0.086, -0.44), Vector3(side * 0.25, 0.088, -0.36)])
		model.use(Surface.BONE, Color("d6cfb8")).tube(limb, PackedFloat32Array([0.0165, 0.0145, 0.011, 0.006]), 8)
		model.use(Surface.ROPE, Color("8a8a5e")).spar(limb[3], Vector3(0.0, 0.1, -0.13), 0.0032, 0.0032, 5)
		model.use(Surface.POLISHED, BRASS).ball(limb[3], Vector3.ONE * 0.017, 7)
		_coral(model, Vector3(side * 0.02, 0.066, -0.4), Vector3(side * 0.026, 0.06, -0.2), 0.0075, 5)
	harpoon(model, Vector3(0.0, 0.1, -0.78))
	model.use(Surface.ROPE, Color("7d7d52")) # a coil of line under the barrel
	for i in 6:
		model.spar(Vector3(0.0, 0.016, -0.2 - i * 0.011), Vector3(0.0, 0.016, -0.209 - i * 0.011), 0.033, 0.033, 12)
	model.tube(PackedVector3Array([Vector3(0.0, 0.045, -0.26), Vector3(0.03, 0.07, -0.33), Vector3(0.012, 0.1, -0.4)]), PackedFloat32Array([0.0035, 0.0035, 0.0035]), 5)
	model.use(Surface.LEATHER, Color("35463c"))
	model.tube(PackedVector3Array([Vector3(0.0, 0.1, -0.44), Vector3(0.0, 0.16, -0.5), Vector3(0.0, 0.185, -0.57), Vector3(0.0, 0.165, -0.63)]), PackedFloat32Array([0.006, 0.0045, 0.0035, 0.003]), 6)
	model.glow = 0.75
	model.use(Surface.PLAIN, TIDE).ball(Vector3(0.0, 0.155, -0.64), Vector3.ONE * 0.03, 9)
	model.glow = 0.0
	ItemMaker._trigger(model, -0.012, 1.0)


## Its point is at `tip` and it faces -Z.
static func harpoon(model: MeshMaker, tip: Vector3, long := 0.66) -> void:
	model.use(Surface.POLISHED, SILVER.darkened(0.2)).spar(tip + Vector3(0.0, 0.0, long), tip + Vector3(0.0, 0.0, 0.08), 0.0062, 0.0062, 7)
	model.spar(tip + Vector3(0.0, 0.0, 0.1), tip, 0.0135, 0.0006, 6)
	for i in 3: # barbs
		var out := Vector3(cos(TAU * i / 3.0 + PI * 0.5), sin(TAU * i / 3.0 + PI * 0.5), 0.0)
		model.spar(tip + Vector3(0.0, 0.0, 0.05) + out * 0.006, tip + Vector3(0.0, 0.0, 0.115) + out * 0.032, 0.005, 0.0008, 5)


## Half of it's from a volcano and half of it's from the sea, and they don't get on.
static func storm_gun(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Color("25302f"))
	_long_stock(model, -0.36)
	model.use(Surface.IRON, DEEP)
	_barrel(model, [Vector2(0.03, 0.023), Vector2(0.2, 0.021), Vector2(0.4, 0.0175), Vector2(0.52, 0.0165)], 0.01, 0.086)
	for i in 3: # three coral fingers hold the lightning in
		var turn := TAU * i / 3.0 + PI
		var out := Vector3(sin(turn), cos(turn), 0.0)
		var middle := Vector3(0.0, 0.086, 0.0)
		model.use(Surface.BONE, CORAL)
		model.tube(PackedVector3Array([middle + out * 0.016 + Vector3(0.0, 0.0, -0.4), middle + out * 0.034 + Vector3(0.0, 0.0, -0.48), middle + out * 0.052 + Vector3(0.0, 0.0, -0.58), middle + out * 0.044 + Vector3(0.0, 0.0, -0.66), middle + out * 0.02 + Vector3(0.0, 0.0, -0.71)]), PackedFloat32Array([0.0085, 0.0095, 0.008, 0.0065, 0.003]), 8)
		model.ball(middle + out * 0.056 + Vector3(0.0, 0.0, -0.56), Vector3.ONE * 0.017, 6)
		model.ball(middle + out * 0.036 + Vector3(0.0, 0.0, -0.455), Vector3.ONE * 0.015, 6)
	model.glow = 0.7
	model.use(Surface.PLAIN, Color("9ff4ff")).ball(Vector3(0.0, 0.086, -0.6), Vector3.ONE * 0.042, 12)
	model.glow = 0.5
	model.use(Surface.PLAIN, TIDE)
	for i in 5: # coils round the barrel
		model.spar(Vector3(0.0, 0.086, -0.14 - i * 0.045), Vector3(0.0, 0.086, -0.149 - i * 0.045), 0.0245 - i * 0.0008, 0.0245 - i * 0.0008, 12)
	model.use(Surface.PLAIN, EMBER).box(Vector3(0.0225, -0.036, 0.19), Vector3(0.004, 0.022, 0.1), 0.001)
	model.glow = 0.0
	model.use(Surface.IRON, CINDER.lightened(0.1))
	_bands(model, [-0.34, -0.12], 0.0295)
	ItemMaker._lock(model, Vector3(0.0235, 0.058, -0.05), 1.0)
	ItemMaker._trigger(model, -0.012, 1.0)
