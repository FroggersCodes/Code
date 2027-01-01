@tool
class_name TotemMaker
## Carves the totems: three faces on top of each other, one for everybody who keeps it. They stand on the ground and
## face +Z, and they're as long as your arm. A face that's asleep has its eyes shut.

enum Face { SMITH, TWINS, CAPTAIN, FISH, KRAKEN, KING }

const HIGH := 0.66
const WIDE := 0.235 # of one face
const LEVEL := 0.178 # from one face to the next
const FIRST := 0.128 # the middle of the lowest one
const FRONT := 0.47 # how far the eyes are from the middle of a face that's 1 metre wide

const BASALT := Color("57504d")
const BRONZE := Color("a8713a")
const FIRE := Color("ff8a2b")
const JADE := Color("55756b")
const SHELL := Color("cdbda6")
const DEEP := Color("4dffd6")

## Whose faces they are, from the bottom up.
const FACES: Dictionary[Good.Look, Array] = {
	Good.Look.EMBER_TOTEM: [Face.SMITH, Face.TWINS, Face.CAPTAIN],
	Good.Look.TIDE_TOTEM: [Face.FISH, Face.KRAKEN, Face.KING],
}
## Where the eyes are in a face that's 1 metre wide, and how big.
const EYES: Dictionary[Face, Array] = {
	Face.SMITH: [Vector2(0.19, 0.045), Vector2(0.115, 0.05)],
	Face.TWINS: [Vector2(0.285, 0.075), Vector2(0.075, 0.06)],
	Face.CAPTAIN: [Vector2(0.18, 0.03), Vector2(0.115, 0.055)],
	Face.FISH: [Vector2(0.27, 0.16), Vector2(0.1, 0.1)],
	Face.KRAKEN: [Vector2(0.215, 0.09), Vector2(0.15, 0.115)],
	Face.KING: [Vector2(0.175, 0.05), Vector2(0.105, 0.05)],
}

static var _faces: Dictionary[Face, MeshMaker] = {} # nearly white, so they can be tinted
static var _lock := Mutex.new() # dungeons get drawn on several threads at once


## With all its eyes open.
static func draw(model: MeshMaker, look: Good.Look) -> void:
	carve(model, look)
	for level in Totems.FACES:
		eyes(model, look, level, true)


## Which face belongs to one of the three who keep it, counting from the bottom. The numbers are from RoomShapes.Boss.
static func level_of(look: Good.Look, boss: int) -> int:
	return boss if look == Good.Look.EMBER_TOTEM else Totems.FACES - 1 - boss


static func color_of(look: Good.Look) -> Color:
	return FIRE if look == Good.Look.EMBER_TOTEM else DEEP


## Everything except for the eyes.
static func carve(model: MeshMaker, look: Good.Look) -> void:
	var is_ember := look == Good.Look.EMBER_TOTEM
	var stone := BASALT if is_ember else JADE
	var metal := BRONZE if is_ember else SHELL
	var before := model.place
	for level in Totems.FACES:
		_lock.lock()
		var face: Face = FACES[look][level]
		if face not in _faces:
			_faces[face] = _sculpt(face)
		var white := _faces[face]
		_lock.unlock()
		model.stamp(white, _at(level), stone.darkened(0.07 * (level % 2)))
	# The foot fits into the hole in your railing.
	model.use(Surface.ROCK, stone.darkened(0.15))
	model.box(Vector3(0.0, 0.022, 0.0), Vector3(0.17, 0.044, 0.15), 0.008)
	for y: float in [0.045, FIRST + LEVEL * 0.5, FIRST + LEVEL * 1.5]: # a band between every two faces
		model.use(Surface.POLISHED if is_ember else Surface.GEM, metal)
		model.box(Vector3(0.0, y, 0.0), Vector3(0.222, 0.016, 0.196), 0.006)
	if is_ember:
		_dress_ember(model)
	else:
		_dress_tide(model)
	model.place = before


## One pair of eyes, open or shut.
static func eyes(model: MeshMaker, look: Good.Look, level: int, is_awake: bool) -> void:
	var face: Face = FACES[look][level]
	var where: Vector2 = EYES[face][0]
	var size: Vector2 = EYES[face][1]
	var stone := BASALT if look == Good.Look.EMBER_TOTEM else JADE
	var before := model.place
	model.place = before * _at(level)
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * where.x, where.y, -FRONT + 0.14)
		if is_awake:
			model.glow = 1.0
			model.use(Surface.PLAIN, color_of(look)).ball(middle, Vector3(size.x * 1.95, size.y * 1.95, 0.12), 14)
			model.use(Surface.PLAIN, color_of(look).lerp(Color.WHITE, 0.65)).ball(middle + Vector3(0.0, -size.y * 0.5, -0.045), Vector3(size.x * 0.75, size.y * 0.62, 0.035), 10) # they're looking down
			model.glow = 0.0
		else:
			model.use(Surface.ROCK, stone.lightened(0.06)).ball(middle, Vector3(size.x * 2.15, size.y * 2.2, 0.2), 14)
			model.use(Surface.PLAIN, stone.darkened(0.75))
			var seam := PackedVector3Array()
			for i in 7:
				var across := i / 3.0 - 1.0
				seam.append(middle + Vector3(across * size.x * 0.82, -size.y * (0.1 + 0.42 * (1.0 - across * across)), -0.094 + 0.052 * across * across))
			model.tube(seam, Fittings._same(0.011, seam.size()), 5)
	model.place = before


## Turned round, because Clay's faces look the other way.
static func _at(level: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * WIDE), Vector3(0.0, FIRST + LEVEL * level, 0.0))


# --- What they're wearing -------------------------------------------------------------

## Hammers for ears at the bottom, and a captain's hat on top.
static func _dress_ember(model: MeshMaker) -> void:
	for side: float in [-1.0, 1.0]:
		var ear := Vector3(side * 0.125, FIRST + 0.018, 0.0)
		model.use(Surface.POLISHED, BRONZE).spar(ear - Vector3(side * 0.02, 0.0, 0.0), ear + Vector3(side * 0.03, 0.0, 0.0), 0.014, 0.014, 8)
		model.use(Surface.IRON, Color("6c6866")).box(ear + Vector3(side * 0.038, 0.0, 0.0), Vector3(0.032, 0.05, 0.085), 0.006)
		# A ring in the twins' outside ears.
		var ring := PackedVector3Array()
		for i in 11:
			ring.append(Vector3(side * 0.124, FIRST + LEVEL - 0.022, 0.012) + Vector3(0.0, cos(TAU * i / 10.0), sin(TAU * i / 10.0)) * 0.02)
		model.use(Surface.POLISHED, Color("d9a441")).tube(ring, Fittings._same(0.0042, ring.size()), 6, false)
	# Veins of fire down the sides.
	model.glow = 0.75
	model.use(Surface.PLAIN, FIRE.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		for level in Totems.FACES:
			var path := PackedVector3Array()
			for i in 9:
				path.append(Vector3(side * 0.1078, FIRST + LEVEL * level - 0.062 + i * 0.0155, -0.03 + 0.011 * sin(i * 1.9 + level * 1.7 + side) + 0.007 * sin(i * 4.3 + level)))
			model.tube(path, PackedFloat32Array([0.0006, 0.0022, 0.0014, 0.0026, 0.0018, 0.0028, 0.0015, 0.002, 0.0006]), 5)
	model.glow = 0.0
	# Three corners, one of them at the front.
	var brim := FIRST + LEVEL * 2.0 + 0.085
	model.use(Surface.ROCK, BASALT.darkened(0.3))
	model.lathe(Vector3(0.0, brim, 0.0), PackedVector2Array([Vector2(0.088, -0.006), Vector2(0.088, 0.03), Vector2(0.074, 0.06), Vector2(0.04, 0.074), Vector2(0.0, 0.077)]), 16)
	var flaps: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in 37:
		var turn := TAU * i / 36.0
		var corner := pow(0.5 + 0.5 * cos(3.0 * (turn - PI * 0.5)), 1.6)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		flaps[0].append(out * 0.082 + Vector3.UP * (brim + 0.0))
		flaps[1].append(out * lerpf(0.108, 0.158, corner) + Vector3.UP * (brim + lerpf(0.066, 0.03, corner)))
	model.slab(flaps, 0.011)
	model.use(Surface.POLISHED, BRONZE)
	var edge := PackedVector3Array()
	for point in flaps[1]:
		edge.append(point + Vector3.UP * 0.001)
	model.tube(edge, Fittings._same(0.006, edge.size()), 6, false)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, brim + 0.046, 0.086))
	Bones.skull(model, 0.046, Color("d8c79c"), 0.4, 0.8)
	model.place = before


## A light for the fish, arms for the kraken and a crown for the king.
static func _dress_tide(model: MeshMaker) -> void:
	var stalk := PackedVector3Array()
	for i in 9:
		var share := i / 8.0
		stalk.append(Vector3(0.075 * sin(share * 2.2), FIRST + 0.072 - 0.045 * share * share + 0.016 * sin(share * PI), 0.102 + 0.062 * sin(share * 1.9)))
	model.use(Surface.ROCK, JADE.darkened(0.25)).tube(stalk, PackedFloat32Array([0.011, 0.01, 0.009, 0.008, 0.007, 0.0065, 0.006, 0.006, 0.006]), 8)
	model.glow = 0.9
	model.use(Surface.PLAIN, DEEP).ball(stalk[-1] - Vector3.UP * 0.012, Vector3.ONE * 0.027, 10)
	model.glow = 0.0
	model.use(Surface.BONE, SHELL)
	for i in 9: # far too many teeth
		var across := (i - 4.0) / 4.0
		var long := 0.034 if i % 2 == 0 else 0.024
		var root := Vector3(across * 0.072, FIRST - 0.018 - 0.014 * across * across, 0.104 - 0.018 * across * across)
		model.spar(root, root - Vector3(0.0, long, -0.006), 0.0066, 0.0012, 6)
		var under := root - Vector3(-0.009, 0.046 - 0.02 * across * across, 0.0)
		if i < 8:
			model.spar(under, under + Vector3(0.0, long * 0.7, 0.005), 0.0058, 0.0012, 6)
	# Arms that curl round the sides, and one under its chin.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var arm := PackedVector3Array()
			var thick := PackedFloat32Array()
			for j in 13:
				var share := j / 12.0
				var turn := lerpf(PI * 0.5 + 0.34 + i * 0.1, -0.5 - i * 0.55, share)
				var out := 0.118 + 0.011 * sin(share * PI) - (0.02 if share > 0.9 else 0.0)
				arm.append(Vector3(side * out * cos(turn), FIRST + LEVEL - 0.026 - i * 0.022 + 0.016 * sin(share * 4.0 + i * 0.7), out * 0.95 * sin(turn)))
				thick.append(lerpf(0.017, 0.006, share))
			model.use(Surface.ROCK, JADE.darkened(0.12 + 0.07 * i)).tube(arm, thick, 8)
			model.use(Surface.GEM, SHELL)
			for j in range(1, 9, 2):
				model.ball(arm[j] + Vector3(arm[j].x, 0.0, arm[j].z).normalized() * thick[j] * 0.86, Vector3.ONE * thick[j] * 0.8, 6)
	# The king's hair is weed, and his crown has seen better days.
	for i in 7:
		var x := (i - 3.0) * 0.022
		var lock := PackedVector3Array()
		for j in 5:
			lock.append(Vector3(x * (1.0 - 0.07 * j) + 0.005 * sin(j * 1.8 + i), FIRST + LEVEL * 2.0 - 0.036 - j * (0.0135 if i % 2 else 0.016), 0.108 + 0.009 * sin(j * 0.9) - 0.02 * absf(i - 3.0) / 3.0))
		model.use(Surface.ROCK, JADE.darkened(0.22 if i % 2 else 0.1)).tube(lock, PackedFloat32Array([0.0125, 0.0125, 0.0105, 0.008, 0.002]), 7)
	var rim := FIRST + LEVEL * 2.0 + 0.084
	model.use(Surface.GEM, SHELL)
	model.lathe(Vector3(0.0, rim, 0.0), PackedVector2Array([Vector2(0.0, 0.006), Vector2(0.096, 0.006), Vector2(0.096, -0.008), Vector2(0.107, -0.006), Vector2(0.109, 0.018), Vector2(0.099, 0.022), Vector2(0.0, 0.016)]), 24)
	for i in 8:
		var out := Vector3(sin(TAU * i / 8.0), 0.0, cos(TAU * i / 8.0))
		var tall := 0.07 if i % 2 == 0 else 0.046
		if i == 3: # somebody's broken this one off
			tall = 0.014
		model.use(Surface.GEM, SHELL).spar(out * 0.101 + Vector3.UP * (rim + 0.01), out * 0.112 + Vector3.UP * (rim + 0.01 + tall), 0.0135, 0.004, 8)
		if i % 2 == 0:
			model.glow = 0.12
			model.ball(out * 0.112 + Vector3.UP * (rim + 0.015 + tall), Vector3.ONE * 0.019, 10)
			model.glow = 0.0
	Coral.grow(model, Coral.Kind.FINGERS, Coral.on(Vector3(-0.075, FIRST + LEVEL * 1.5, -0.07), Vector3(-0.7, 0.4, -0.7)), 0.075, Coral.PINK)
	Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(Vector3(0.1, FIRST + LEVEL * 0.5, -0.03), Vector3.RIGHT), 0.13, Color.WHITE)


# --- Sculpting a face -----------------------------------------------------------------

static func _sculpt(face: Face) -> MeshMaker:
	var ups := PackedFloat32Array([90.0, 72.0, 56.0, 46.0, 40.0, 35.0, 30.0, 25.0, 20.5, 16.0, 11.5, 7.0, 2.5, -2.0, -6.5, -11.0, -15.5, -20.0, -24.5, -29.0, -33.5, -38.0, -43.0, -50.0, -60.0, -74.0, -90.0])
	var rows := Clay.sculpt(_shape_of.bind(face), 52, ups, 0.8)
	var model := MeshMaker.new(3)
	model.grain = 0.3
	model.shade_by = func(point: Vector3) -> float: # dark where it's carved
		var side := Vector3(absf(point.x), point.y, point.z)
		return (1.0 - 0.8 * smoothstep(0.0, 0.06, -_whole(side, face))) * lerpf(0.62, 1.0, smoothstep(-0.44, -0.36, -absf(point.y)))
	model.use(Surface.ROCK, Color.WHITE).shell(rows)
	model.shade_by = Callable()
	return model


## Before anything's carved out. Only works for the +X half.
static func _whole(p: Vector3, face: Face) -> float:
	var gap := Clay.block(p, Vector3(0.0, 0.0, 0.03), Vector3(0.345, 0.26, 0.26), 0.115)
	match face:
		Face.SMITH:
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.02, 0.1, -0.49), Vector3(0.36, 0.25, -0.38), 0.078), 0.035) # cross
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.1, -0.44), Vector3(0.0, -0.06, -0.5), 0.07), 0.03)
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.075, -0.075, -0.45), Vector3(0.075, 0.055, 0.08)), 0.03)
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.27, -0.05, -0.36), Vector3(0.12, 0.09, 0.11)), 0.05)
			gap = Clay.melt(gap, Clay.block(p, Vector3(0.0, -0.31, -0.38), Vector3(0.21, 0.05, 0.05), 0.07), 0.04) # his beard's made of iron
		Face.TWINS:
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.1, 0.235, -0.42), Vector3(0.35, 0.19, -0.38), 0.065), 0.035)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.2, 0.13, -0.4), Vector3(0.2, -0.09, -0.49), 0.045), 0.03)
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.2, -0.215, -0.39), Vector3(0.15, 0.085, 0.1)), 0.035)
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.2, -0.35, -0.35), Vector3(0.14, 0.07, 0.12)), 0.04)
		Face.CAPTAIN:
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.04, 0.135, -0.46), Vector3(0.34, 0.12, -0.38), 0.07), 0.035)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.12, -0.44), Vector3(0.0, -0.06, -0.55), 0.055), 0.03)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.03, -0.135, -0.47), Vector3(0.27, -0.215, -0.41), 0.066), 0.025) # a moustache
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.27, -0.215, -0.41), Vector3(0.35, -0.1, -0.37), 0.045), 0.03)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, -0.28, -0.4), Vector3(0.0, -0.37, -0.43), 0.09), 0.04)
		Face.FISH:
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.27, 0.16, -0.34), Vector3(0.17, 0.17, 0.16)), 0.04)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.01, -0.45), Vector3(0.34, -0.09, -0.34), 0.065), 0.035)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, -0.3, -0.47), Vector3(0.34, -0.2, -0.34), 0.08), 0.035)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.33, -0.3), Vector3(0.0, 0.1, -0.42), 0.06), 0.05)
		Face.KRAKEN:
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.215, 0.1, -0.32), Vector3(0.24, 0.235, 0.17)), 0.04)
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.06, 0.28, -0.37), Vector3(0.36, 0.22, -0.3), 0.07), 0.04) # heavy lids
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.13, -0.4), Vector3(0.13, 0.16, 0.1)), 0.06)
		Face.KING:
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.05, 0.19, -0.47), Vector3(0.34, 0.1, -0.38), 0.066), 0.035) # sad
			gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.16, -0.44), Vector3(0.0, -0.06, -0.55), 0.055), 0.03)
			gap = Clay.melt(gap, Clay.egg(p, Vector3(0.25, -0.05, -0.37), Vector3(0.1, 0.075, 0.1)), 0.04)
	return gap


static func _shape_of(point: Vector3, face: Face) -> float:
	var p := Vector3(absf(point.x), point.y, point.z)
	var gap := _whole(p, face)
	var where: Vector2 = EYES[face][0]
	var size: Vector2 = EYES[face][1]
	gap = Clay.carve(gap, Clay.egg(p, Vector3(where.x, where.y, -FRONT), Vector3(size.x * 1.12, size.y * 1.12, 0.17)), 0.02)
	match face:
		Face.SMITH: # he's gritting his teeth
			gap = Clay.carve(gap, Clay.block(p, Vector3(0.0, -0.19, -0.48), Vector3(0.19, 0.018, 0.08), 0.02), 0.012)
			for x: float in [0.0, 0.09, 0.18]:
				gap = Clay.carve(gap, Clay.bar(p, Vector3(x, -0.255, -0.5), Vector3(x * 1.1, -0.42, -0.47), 0.024), 0.012)
		Face.TWINS: # one line down the middle, and a mouth on either side
			gap = Clay.carve(gap, Clay.block(p, Vector3(0.0, 0.0, -0.44), Vector3(0.008, 0.45, 0.14), 0.014), 0.012)
			gap = Clay.carve(gap, Clay.egg(p, Vector3(0.2, -0.215, -0.49), Vector3(0.11, 0.028, 0.11)), 0.012)
		Face.CAPTAIN:
			gap = Clay.carve(gap, Clay.egg(p, Vector3(0.0, -0.24, -0.47), Vector3(0.11, 0.035, 0.1)), 0.015)
		Face.FISH:
			gap = Clay.carve(gap, Clay.egg(p, Vector3(0.0, -0.145, -0.47), Vector3(0.36, 0.105, 0.2)), 0.015)
		Face.KRAKEN:
			for y: float in [-0.1, -0.18, -0.26]: # wrinkles
				gap = Clay.carve(gap, Clay.bar(p, Vector3(0.0, y, -0.5), Vector3(0.14, y + 0.03, -0.44), 0.018), 0.012)
		Face.KING:
			gap = Clay.carve(gap, Clay.egg(p, Vector3(0.0, -0.17, -0.45), Vector3(0.12, 0.028, 0.1)), 0.012)
	return gap
