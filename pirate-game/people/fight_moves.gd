@tool
class_name FightMoves
## How skeletons fight: climbing out of the ground, standing guard, swinging, shooting and
## staggering. Person calls these to set the joints in a Figure. Places are in metres from
## the spot between their feet, and they face -Z.

const Joint := Figure.Joint
const DEPTH := 2.0 # how far down they start, in metres

## Three swings: down from the right shoulder, across from the left, and straight down with
## both hands. Each step has how far through it is, where the fist goes, where the weapon
## points, which way its edge faces, how far the body turns left, how far it leans forwards,
## and how it speeds up. They wind up from 0 to 1, hit at HIT, and are back on guard at 2.
const SWINGS: Array[Array] = [
	[
		[0.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, 1.0],
		[1.0, Vector3(0.46, 1.66, 0.06), Vector3(0.25, 0.62, 0.75), Vector3(0.15, 0.78, -0.6), -0.75, -0.1, 0.5],
		[1.22, Vector3(0.12, 1.3, -0.6), Vector3(0.0, 0.35, -0.94), Vector3(-0.6, -0.75, -0.3), 0.15, 0.3, 1.8],
		[1.55, Vector3(-0.3, 0.86, -0.42), Vector3(-0.8, -0.45, -0.4), Vector3(-0.35, -0.55, 0.75), 0.75, 0.45, 0.6],
		[2.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, -1.8],
	],
	[
		[0.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, 1.0],
		[1.0, Vector3(-0.32, 1.4, -0.22), Vector3(-0.75, 0.45, 0.48), Vector3(-0.6, 0.0, -0.8), 0.85, 0.05, 0.5],
		[1.22, Vector3(0.1, 1.25, -0.62), Vector3(-0.1, 0.22, -0.97), Vector3(0.95, -0.2, -0.2), 0.05, 0.2, 1.8],
		[1.55, Vector3(0.6, 1.1, -0.22), Vector3(0.88, -0.1, -0.2), Vector3(0.2, -0.4, 0.9), -0.75, 0.2, 0.6],
		[2.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, -1.8],
	],
	[
		[0.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, 1.0],
		[1.0, Vector3(0.09, 1.94, 0.06), Vector3(0.05, 0.3, 0.95), Vector3(0.0, 0.95, -0.3), 0.0, -0.35, 0.5],
		[1.22, Vector3(0.05, 1.3, -0.58), Vector3(0.0, 0.1, -0.99), Vector3(0.0, -0.99, -0.1), 0.0, 0.35, 1.8],
		[1.55, Vector3(0.04, 0.66, -0.52), Vector3(0.0, -0.62, -0.78), Vector3(0.0, -0.78, 0.62), 0.0, 0.8, 0.6],
		[2.0, Vector3(0.28, 1.08, -0.38), Vector3(-0.15, 0.8, -0.6), Vector3(-0.1, -0.6, -0.8), 0.0, 0.1, -1.8],
	],
	[ # With a pike or a trident the first two are thrusts: one at your chest, and one from over the shoulder.
		[0.0, Vector3(0.24, 1.0, -0.2), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.4), 0.0, 0.1, 1.0],
		[1.0, Vector3(0.36, 1.08, 0.3), Vector3(-0.16, 0.14, -0.98), Vector3(0.0, 1.0, 0.15), -0.7, 0.05, 0.5],
		[1.22, Vector3(0.14, 1.2, -0.62), Vector3(-0.05, 0.02, -1.0), Vector3(0.0, 1.0, 0.0), 0.4, 0.45, 2.2],
		[1.55, Vector3(0.18, 1.14, -0.46), Vector3(-0.06, -0.02, -1.0), Vector3(0.0, 1.0, 0.0), 0.25, 0.35, 0.6],
		[2.0, Vector3(0.24, 1.0, -0.2), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.4), 0.0, 0.1, -1.8],
	],
	[
		[0.0, Vector3(0.24, 1.0, -0.2), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.4), 0.0, 0.1, 1.0],
		[1.0, Vector3(0.34, 1.72, 0.18), Vector3(-0.08, -0.12, -0.99), Vector3(0.0, 1.0, -0.1), -0.6, -0.15, 0.5],
		[1.22, Vector3(0.14, 1.42, -0.6), Vector3(-0.04, -0.24, -0.97), Vector3(0.0, 1.0, -0.2), 0.35, 0.5, 2.2],
		[1.55, Vector3(0.16, 1.28, -0.46), Vector3(-0.05, -0.28, -0.96), Vector3(0.0, 1.0, -0.2), 0.2, 0.4, 0.6],
		[2.0, Vector3(0.24, 1.0, -0.2), Vector3(-0.3, 0.42, -0.86), Vector3(0.0, 0.9, 0.4), 0.0, 0.1, -1.8],
	],
]
const HIT := 1.22
const SLAM := 2 # which swing uses both hands
const THRUST := 3 # added to the number of a swing if it's made with a pole
const ON_POLE := 0.5 # metres from one hand to the other


## Knees bent, weapon up. `way` is where they're moving, as right and forwards, and `stride`
## is how far through a step they are.
static func guard(figure: Figure, stride: float, way: Vector2, speed: float, time: float, has_pole := false) -> void:
	_stance(figure, stride, way, speed)
	figure.bend(Joint.HIPS, -0.12, -0.12, 0.02 * sin(time * 2.1))
	figure.bend(Joint.CHEST, -0.22, -0.1 + 0.05 * sin(time * 1.3))
	figure.flatten_feet()
	figure.stand_on_feet()
	var sway := Vector3(0.02 * sin(time * 2.3), 0.025 * sin(time * 3.1), 0.0)
	if has_pole:
		_hold_pole(figure, Vector3(0.24, 1.0, -0.2) + sway, Vector3(-0.3, 0.42 + 0.05 * sin(time * 1.9), -0.86), Vector3(0.0, 0.9, 0.4))
		return
	figure.reach(true, Vector3(0.28, 1.08, -0.38) + sway, Vector3(0.7, -0.8, 0.3))
	figure.point(true, Vector3(-0.15 + 0.1 * sin(time * 1.9), 0.8, -0.6), Vector3(-0.1, -0.6, -0.8))
	figure.reach(false, Vector3(-0.36, 1.16, -0.3) - sway, Vector3(0.9, -0.6, 0.3))


## Both hands on a shaft. The left one's further along it.
static func _hold_pole(figure: Figure, fist: Vector3, way: Vector3, edge: Vector3) -> void:
	figure.reach(true, fist, Vector3(1.0, -0.35, 0.5))
	figure.point(true, way, edge)
	figure.reach(false, fist + way.normalized() * ON_POLE, Vector3(0.9, -0.7, 0.2))


static func _stance(figure: Figure, stride: float, way: Vector2, speed: float) -> void:
	var stretch := clampf(speed * 0.14, 0.0, 0.5)
	for i in 2:
		var turn := stride + i * PI
		var step := stretch * sin(turn)
		var leg := Joint.LEG_L if i == 0 else Joint.LEG_R
		figure.bend(leg, (0.4 if i == 0 else 0.0) + step * way.y, 0.0, (-0.1 if i == 0 else 0.13) + step * way.x)
		figure.bend(leg + 1, -0.42 - 1.6 * stretch * maxf(cos(turn), 0.0))


## `done` goes from 0 to 2.
static func swing(figure: Figure, kind: int, done: float) -> void:
	var steps := SWINGS[kind]
	var i := 1
	while i < steps.size() - 1 and done > steps[i][0]:
		i += 1
	var from: Array = steps[i - 1]
	var to: Array = steps[i]
	var through := ease(clampf((done - from[0]) / (to[0] - from[0]), 0.0, 1.0), to[6])
	var fist: Vector3 = lerp(from[1], to[1], through)
	var turn: float = lerpf(from[4], to[4], through)
	var lean: float = lerpf(from[5], to[5], through)
	# They step into it.
	var lunge := smoothstep(1.0, 1.3, done) * smoothstep(2.0, 1.6, done)
	figure.bend(Joint.LEG_L, lerpf(0.35, -0.35, lunge), 0.0, -0.1)
	figure.bend(Joint.LEG_R, lerpf(-0.1, 0.72, lunge), 0.0, 0.12)
	figure.bend(Joint.KNEE_L, lerpf(-0.4, -0.3, lunge))
	figure.bend(Joint.KNEE_R, lerpf(-0.35, -0.75, lunge))
	figure.bend(Joint.HIPS, -0.05 - 0.45 * lean, 0.4 * turn)
	figure.bend(Joint.CHEST, -0.05 - 0.55 * lean, 0.6 * turn)
	figure.flatten_feet()
	figure.stand_on_feet()
	if kind >= THRUST:
		_hold_pole(figure, fist, lerp(from[2], to[2], through), lerp(from[3], to[3], through))
		return
	figure.reach(true, fist, Vector3(1.0, -0.35, 0.35))
	figure.point(true, lerp(from[2], to[2], through), lerp(from[3], to[3], through))
	if kind == SLAM:
		figure.reach(false, fist + Vector3(-0.07, -0.02, 0.02), Vector3(1.0, -0.35, 0.35))
	else: # the other arm goes the opposite way
		figure.reach(false, Vector3(-0.4 + 0.12 * turn, 1.12 - 0.12 * lean, -0.18 + 0.3 * turn), Vector3(0.9, -0.5, 0.4))


## Points a gun. `up` is how high to aim, in radians. `kick` goes from 1 to 0 after firing. Long ones need both hands
## and a shoulder.
static func aim(figure: Figure, up: float, kick: float, is_long := false) -> void:
	_stance(figure, 0.0, Vector2.ZERO, 0.0)
	figure.bend(Joint.HIPS, -0.02, -0.45)
	figure.bend(Joint.CHEST, 0.04 + 0.15 * kick, -0.35)
	figure.flatten_feet()
	figure.stand_on_feet()
	var way := Vector3(0.0, sin(up), -cos(up))
	if is_long:
		var fist := Vector3(0.1, 1.37, 0.0) + way * (0.34 - 0.08 * kick)
		figure.reach(true, fist, Vector3(0.9, -0.8, 0.3))
		figure.point(true, Vector3(0.0, cos(up), sin(up) + 0.25 * kick), way + Vector3.UP * 0.25 * kick)
		figure.reach(false, fist + way * 0.34 + Vector3(-0.03, -0.02, 0.0), Vector3(0.5, -1.0, 0.1))
		return
	figure.reach(true, Vector3(0.12, 1.46, 0.0) + way * (0.6 - 0.12 * kick) + Vector3.UP * 0.1 * kick, Vector3(0.6, -0.9, 0.1))
	figure.point(true, Vector3(0.0, cos(up), sin(up) + 0.6 * kick), way + Vector3.UP * 0.6 * kick)
	figure.reach(false, Vector3(-0.3, 1.0, 0.1), Vector3(0.9, -0.3, 0.6))


## Rams a new ball down the barrel.
static func load_gun(figure: Figure, time: float) -> void:
	_stance(figure, 0.0, Vector2.ZERO, 0.0)
	figure.bend(Joint.HIPS, -0.05)
	figure.bend(Joint.CHEST, -0.28)
	figure.flatten_feet()
	figure.stand_on_feet()
	figure.reach(true, Vector3(0.12, 1.08, -0.3), Vector3(0.9, -0.7, 0.2))
	figure.point(true, Vector3(0.15, 0.35, 0.9), Vector3(-0.15, 0.95, -0.3))
	figure.reach(false, Vector3(0.05, 1.46 + 0.1 * sin(time * 9.0), -0.36), Vector3(1.0, 0.0, 0.2))


## Knocked off balance. `much` goes from 1 to 0, and `side` is -1 or 1.
static func reel(figure: Figure, much: float, side: float) -> void:
	figure.bend(Joint.LEG_L, 0.2 + 0.5 * much, 0.0, -0.12)
	figure.bend(Joint.LEG_R, -0.15 - 0.3 * much, 0.0, 0.14)
	figure.bend(Joint.KNEE_L, -0.35 - 0.3 * much)
	figure.bend(Joint.KNEE_R, -0.3 - 0.4 * much)
	figure.bend(Joint.HIPS, 0.3 * much, 0.35 * side * much)
	figure.bend(Joint.CHEST, 0.45 * much - 0.1, 0.5 * side * much, 0.2 * side * much)
	figure.flatten_feet(1.0 - 0.4 * much)
	figure.stand_on_feet()
	figure.reach(true, Vector3(0.3, 1.1, -0.35).lerp(Vector3(0.68, 1.5, 0.05), much), Vector3(0.8, -0.6, 0.4))
	figure.reach(false, Vector3(-0.3, 1.1, -0.35).lerp(Vector3(-0.66, 1.62, -0.1), much), Vector3(0.8, -0.6, 0.4))


## How deep they still are while climbing out. `done` goes from 0 to 1.
static func buried(done: float) -> float:
	return DEPTH * (1.0 - smoothstep(0.12, 0.5, done) * 0.42 - smoothstep(0.5, 0.92, done) * 0.58)


## Hands first, then they push themselves up.
static func rise(figure: Figure, done: float, time: float) -> void:
	var deep := buried(done)
	var up := smoothstep(0.55, 0.98, done) # from crouching to standing
	figure.bend(Joint.HIPS, -0.5 * (1.0 - up))
	figure.bend(Joint.CHEST, -0.1 - 0.45 * (1.0 - up) * smoothstep(0.3, 0.6, done))
	figure.bend(Joint.LEG_L, lerpf(1.3, 0.15, up), 0.0, -0.1)
	figure.bend(Joint.KNEE_L, lerpf(-1.8, -0.25, up))
	figure.bend(Joint.LEG_R, lerpf(-0.2, 0.0, up), 0.0, 0.1)
	figure.bend(Joint.KNEE_R, lerpf(-1.2, -0.2, up))
	var claw := sin(time * 9.0) * (1.0 - smoothstep(0.25, 0.5, done)) # scrabbling at the edge
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(0.3 * side, deep + 0.06 + 0.1 * claw * side, -0.3)
		var low := Vector3(0.28 * side, 1.02, -0.22)
		figure.reach(side > 0.0, edge.lerp(low, up), Vector3(1.0, 0.3 - up, 0.3))
