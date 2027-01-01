@tool
class_name StoneKing
## A statue as tall as a mast: an old king, up to his chest in the sea, with a crown of coral and a trident. One hand lies
## on the stones in front of him. He faces +Z, and the middle of his chest is at the origin, at sea level.

const STONE := Color("b3ab98")
const BRONZE := Color("7fa596") # it's been in the sea for a very long time
const GREEN := Color(0.62, 0.78, 0.52)
const HEAD := 8.6 # metres tall
const HEAD_AT := Vector3(0.0, 11.4, 0.6)
## Where his eyes are, for putting lights in.
const EYES: Array[Vector3] = [Vector3(-1.06, 11.45, 3.5), Vector3(1.06, 11.45, 3.5)]
const SHAFT := Vector3(15.6, 0.0, 13.2) # of the trident
const PALM := Vector3(-15.2, 1.75, 13.6)


static func draw(model: MeshMaker) -> void:
	var before := model.place
	var home := before.affine_inverse()
	model.paint_by = func(point: Vector3) -> Color: return _weathered(home * model.place * point)
	_bust(model, before)
	_head(model, before)
	model.place = before
	_arms(model)
	model.paint_by = Callable()
	_trident(model)
	_growth(model)
	model.place = before


## Green where the sea gets to it, with dark streaks where the rain runs down.
static func _weathered(at: Vector3) -> Color:
	var wet := smoothstep(2.6, 0.4, at.y + 1.5 * Crags.bump(at * 0.9))
	var streak := smoothstep(0.1, 0.75, Crags.bump(Vector3(at.x * 2.1, at.y * 0.28, at.z * 2.1) + Vector3(50.0, 0.0, 0.0)))
	return Color.WHITE.lerp(Color(0.72, 0.72, 0.68), streak * 0.8).lerp(GREEN, wet * 0.85)


static func _rows(from: float, to: float, count: int) -> PackedFloat32Array:
	var ups := PackedFloat32Array()
	for i in count:
		ups.append(lerpf(from, to, float(i) / (count - 1)))
	return ups


## Chest and shoulders, with a cloak over them.
static func _bust(model: MeshMaker, home: Transform3D) -> void:
	const SIZE := 24.0
	model.place = home * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SIZE), Vector3(0.0, 0.0, -1.0))
	model.use(Surface.ROCK, STONE)
	model.grain = 1.0 / SIZE
	model.shade_by = func(point: Vector3) -> float: return clampf(0.95 + 1.7 * (_cloth(point) - 0.012), 0.55, 1.0)
	model.shell(Clay.sculpt(_chest, 84, _rows(90.0, -42.0, 30), 0.95))
	model.shade_by = Callable()
	model.grain = 1.0


static func _chest(point: Vector3) -> float:
	var p := Vector3(absf(point.x), point.y, point.z)
	var gap := Clay.egg(p, Vector3(0.0, -0.12, 0.02), Vector3(0.36, 0.42, 0.25))
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.33, 0.08, 0.02), Vector3(0.155, 0.165, 0.16)), 0.09) # shoulders
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.13, 0.06, -0.15), Vector3(0.15, 0.13, 0.1)), 0.07) # chest
	gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.1, 0.03), Vector3(0.0, 0.38, -0.01), 0.115), 0.09) # neck
	gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.2, 0.06), Vector3(0.3, 0.19, 0.03), 0.055), 0.07)
	return gap - _cloth(point)


## The folds of his cloak. It leaves the middle of his chest bare.
static func _cloth(point: Vector3) -> float:
	var side := absf(point.x)
	var over := smoothstep(0.1, 0.17, side + maxf(point.z, 0.0) * 1.4 - maxf(0.12 - point.y, 0.0) * 0.1)
	return over * (0.012 + 0.014 * sin(point.x * 52.0 + point.y * 11.0 + point.z * 31.0) * smoothstep(0.3, 0.05, point.y))


static func _head(model: MeshMaker, home: Transform3D) -> void:
	model.place = home * Transform3D((Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.12)).scaled(Vector3.ONE * HEAD), HEAD_AT)
	model.use(Surface.ROCK, STONE)
	model.grain = 1.0 / HEAD
	model.shade_by = func(point: Vector3) -> float:
		var side := Vector3(absf(point.x), point.y, point.z)
		return 1.0 - 0.7 * (1.0 - smoothstep(0.03, 0.11, side.distance_to(Vector3(0.125, -0.005, -0.36))))
	model.shell(Clay.sculpt(_face, 46, PackedFloat32Array([90.0, 72.0, 56.0, 42.0, 30.0, 21.0, 14.0, 10.0, 6.5, 3.5, 0.5, -2.5, -5.5, -8.5, -12.0, -15.5, -18.5, -21.5, -24.5, -27.5, -30.5, -33.0, -35.5, -39.0, -43.0, -48.0, -54.0, -62.0, -73.0, -90.0])))
	model.shade_by = Callable()
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(0.345 * side, -0.03, 0.03), Vector3(0.07, 0.24, 0.15), 12)
	_beard(model)
	_crown(model)
	model.grain = 1.0


## Somebody stern and very old, with nothing in his eyes.
static func _face(point: Vector3) -> float:
	var p := Vector3(absf(point.x), point.y, point.z)
	var gap := HeadMaker._solid(point, Outfit.Face.OLD)
	gap = Clay.melt(gap, Clay.bar(p, Vector3(0.025, 0.062, -0.405), Vector3(0.23, 0.115, -0.285), 0.034), 0.035) # brows
	gap = Clay.carve(gap, Clay.egg(p, Vector3(0.125, 0.004, -0.41), Vector3(0.075, 0.04, 0.12)), 0.018)
	return gap


## Long locks that curl like the arms of an octopus.
static func _beard(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.ROCK, STONE.darkened(0.05))
	for layer in 2:
		var count := 13 if layer == 0 else 10
		for i in count:
			var across := (i - (count - 1) * 0.5) / ((count - 1) * 0.5) # -1 to 1, from ear to ear
			var angle := across * (1.32 - layer * 0.24)
			var out := Vector3(sin(angle), 0.0, -cos(angle))
			var long := lerpf(1.0, 0.44, absf(across)) * random.randf_range(0.85, 1.1) * (1.0 - layer * 0.16)
			var from := out * Vector3(0.27, 0.0, 0.34) + Vector3(0.0, -0.27 + 0.2 * absf(across) * absf(across) - layer * 0.035, -0.03)
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			var curl := random.randf_range(0.06, 0.11) * (1.0 if across > 0.0 else -1.0)
			for step in 14:
				var t := step / 13.0
				var swing := sin(t * 5.2 + i) * 0.045 * t
				var end := maxf(t - 0.72, 0.0) / 0.28 # the tip winds round
				path.append(from + Vector3(out.x * 0.1 * t + swing + curl * sin(end * 4.0) * 0.9, -long * 0.94 * t + curl * signf(curl) * (1.0 - cos(end * 4.0)) * 0.6, out.z * (0.05 + 0.1 * sin(t * 2.2)) - 0.03 * layer))
				radii.append(lerpf(0.058, 0.014, pow(t, 1.2)))
			model.tube(path, radii, 9)
	for side: float in [-1.0, 1.0]: # and a moustache
		model.tube(PackedVector3Array([Vector3(0.0, -0.2, -0.44), Vector3(0.07 * side, -0.215, -0.44), Vector3(0.15 * side, -0.27, -0.4), Vector3(0.2 * side, -0.38, -0.38), Vector3(0.24 * side, -0.47, -0.36), Vector3(0.3 * side, -0.47, -0.33)]),
				PackedFloat32Array([0.02, 0.038, 0.036, 0.03, 0.02, 0.006]), 9)
	for i in 11: # hair down his neck
		var angle := lerpf(1.5, TAU - 1.5, i / 10.0)
		var out := Vector3(sin(angle), 0.0, -cos(angle))
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step in 8:
			var t := step / 7.0
			path.append(out * (0.34 + 0.05 * sin(t * 4.0 + i)) + Vector3(0.0, 0.2 - 0.95 * t, 0.05))
			radii.append(lerpf(0.085, 0.03, t))
		model.tube(path, radii, 8)


static func _crown(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, BRONZE)
	model.grain = 2.0 / HEAD
	var tilt := model.place
	model.place = tilt * Transform3D(Basis(Vector3.RIGHT, 0.08).scaled(Vector3(0.94, 1.0, 1.1)), Vector3(0.0, 0.2, 0.045))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.37, 0.0), Vector2(0.405, 0.0), Vector2(0.41, 0.03), Vector2(0.39, 0.045), Vector2(0.395, 0.15), Vector2(0.415, 0.165), Vector2(0.41, 0.195), Vector2(0.37, 0.195), Vector2(0.36, 0.02)]), 40)
	for i in 11:
		var angle := TAU * i / 11.0 + PI * 0.5
		var out := Vector3(cos(angle), 0.0, -sin(angle))
		var tall := 0.34 if i == 0 else 0.25 - 0.05 * (i % 2)
		var foot := out * 0.395 + Vector3.UP * 0.18
		var top := foot + Vector3.UP * tall + out * 0.06
		model.use(Surface.POLISHED, BRONZE.lightened(0.05 * (i % 2)))
		model.tube(PackedVector3Array([foot, foot.lerp(top, 0.45) + out * 0.02, top]), PackedFloat32Array([0.034, 0.024, 0.008]), 8)
		for side: float in [-1.0, 1.0]: # it branches, like coral
			var along := Vector3(-out.z, 0.0, out.x) * side
			var fork := foot.lerp(top, 0.36)
			model.tube(PackedVector3Array([fork, fork + along * 0.05 + Vector3.UP * 0.04, fork + along * 0.065 + Vector3.UP * 0.12]), PackedFloat32Array([0.019, 0.015, 0.005]), 7)
		model.use(Surface.GEM, Color("dbe9e4")).ball(out * 0.415 + Vector3.UP * 0.1, Vector3.ONE * (0.075 if i == 0 else 0.05), 10)
	model.place = tilt


static func _arms(model: MeshMaker) -> void:
	model.use(Surface.ROCK, STONE)
	for side: float in [-1.0, 1.0]:
		var wrist := Vector3(SHAFT.x + 0.3, 3.1, SHAFT.z - 3.4) if side > 0.0 else PALM + Vector3(-0.5, 0.25, -3.4)
		var elbow := Vector3(14.2 * side, 0.2, 3.2)
		var shoulder := Vector3(9.3 * side, 2.6, -1.3)
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 15:
			var t := i / 14.0
			path.append(shoulder.lerp(elbow, t).lerp(elbow.lerp(wrist, t), t))
			radii.append(lerpf(3.3, 1.3, t) + 0.35 * sin(t * TAU * 1.1) * (1.0 - t * 0.4))
		model.tube(path, radii, 20)
		model.use(Surface.POLISHED, BRONZE) # a bracelet
		var way := (path[14] - path[11]).normalized()
		model.spar(path[12], path[12] + way * 1.1, radii[12] * 1.14, radii[13] * 1.16, 20)
		model.use(Surface.ROCK, STONE)
	# The fist round the trident.
	var grip := SHAFT + Vector3(0.0, 3.3, 0.0)
	model.ball(grip + Vector3(0.95, 0.0, -1.35), Vector3(2.5, 3.7, 2.9), 16, 0.05)
	for i in 4:
		var path := PackedVector3Array()
		var y := 1.35 - i * 0.92
		for step in 9:
			var angle := lerpf(-0.5, 3.9, step / 8.0)
			path.append(grip + Vector3(cos(angle) * 1.15 + 0.05, y + 0.1 * sin(angle), sin(angle) * 1.15))
		model.tube(path, PackedFloat32Array([0.56, 0.55, 0.54, 0.53, 0.52, 0.5, 0.48, 0.44, 0.34]), 11)
	model.tube(PackedVector3Array([grip + Vector3(0.7, 1.6, -1.6), grip + Vector3(-0.5, 2.1, -1.3), grip + Vector3(-1.25, 2.15, -0.3), grip + Vector3(-1.2, 2.0, 0.6)]), PackedFloat32Array([0.75, 0.66, 0.56, 0.42]), 11)
	# The other hand, lying flat.
	model.ball(PALM + Vector3(0.0, 0.1, -0.8), Vector3(4.4, 1.5, 4.4), 16, 0.05)
	for i in 4:
		var x := (i - 1.5) * 1.06
		var long := 3.3 - 0.45 * absf(i - 1.3)
		model.tube(PackedVector3Array([PALM + Vector3(x, 0.25, 0.7), PALM + Vector3(x * 1.06, 0.42, 0.9 + long * 0.45), PALM + Vector3(x * 1.1, 0.05, 0.9 + long * 0.8), PALM + Vector3(x * 1.1, -0.45, 0.9 + long)]), PackedFloat32Array([0.62, 0.58, 0.52, 0.38]), 11)
	model.tube(PackedVector3Array([PALM + Vector3(1.5, 0.0, -1.9), PALM + Vector3(2.8, 0.1, -0.8), PALM + Vector3(3.3, -0.25, 0.6)]), PackedFloat32Array([0.85, 0.68, 0.44]), 11)


static func _trident(model: MeshMaker) -> void:
	const TOP := 20.0
	model.use(Surface.POLISHED, BRONZE)
	model.grain = 3.0
	model.spar(SHAFT + Vector3.DOWN * 4.0, SHAFT + Vector3.UP * TOP, 0.5, 0.42, 14)
	for y: float in [6.6, 7.2, TOP - 1.6, TOP - 0.6]:
		model.lathe(SHAFT + Vector3.UP * y, PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.72, 0.08), Vector2(0.72, 0.3), Vector2(0.45, 0.38)]), 16)
	for side: float in [-1.0, 0.0, 1.0]:
		var foot := SHAFT + Vector3(0.0, TOP, 0.0)
		var tall := 7.6 if side == 0.0 else 6.0
		var path := PackedVector3Array([foot, foot + Vector3(side * 1.9, 0.5, 0.0), foot + Vector3(side * 2.5, 2.0, 0.0), foot + Vector3(side * 2.3, tall * 0.7, 0.0)])
		model.tube(path, PackedFloat32Array([0.46, 0.44, 0.4, 0.34]), 11)
		var tip := foot + Vector3(side * 2.25, tall, 0.0)
		model.spar(path[3], tip, 0.34, 0.03, 9)
		for barb: float in [-1.0, 1.0]:
			model.spar(path[3] + Vector3(0.0, 0.5, 0.0), path[3] + Vector3(barb * 0.95, -0.5, 0.0), 0.24, 0.02, 7)
	model.grain = 1.0


## Coral on his shoulders and barnacles on everything.
static func _growth(model: MeshMaker) -> void:
	var random := model.random
	for spot: Array in [[Vector3(-8.0, 5.4, -0.6), Vector3(-0.3, 1.0, 0.2), 2.5], [Vector3(-9.9, 4.6, 0.8), Vector3(-0.7, 0.8, 0.3), 1.8], [Vector3(8.6, 5.3, -1.2), Vector3(0.4, 1.0, 0.0), 2.1], [Vector3(6.2, 5.2, 0.4), Vector3(0.2, 1.0, 0.5), 1.4]]:
		Coral.clump(model, Coral.on(spot[0], spot[1], random.randf() * TAU), spot[2], spot[2] * 0.5, 4)
	for i in 16:
		var angle := lerpf(0.35, PI - 0.35, i / 15.0)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var at := out * Vector3(10.6, 0.0, 5.4) + Vector3(0.0, random.randf_range(0.2, 1.3), -1.0)
		Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(at, out, angle * 9.0), random.randf_range(1.2, 2.2), Color.WHITE)
	Coral.grow(model, Coral.Kind.STAR, Coral.on(PALM + Vector3(-0.6, 0.86, -0.9), Vector3.UP, 0.5), 2.2, Coral.ORANGE)
